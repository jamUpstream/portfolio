-- Run as postgres. Guest state, temporary scores and simulated timings all roll back.
begin;
do $$
declare
  actor uuid := gen_random_uuid();
  token uuid := gen_random_uuid();
  reader text;
begin
  perform pg_advisory_xact_lock(738915,1);
  foreach reader in array array['anon','authenticated'] loop
    if not has_table_privilege(reader,'public.studio_arcade_scores','SELECT')
       or has_table_privilege(reader,'public.studio_arcade_scores','INSERT,UPDATE,DELETE,TRUNCATE')
       or has_table_privilege(reader,'studio_private.sessions','SELECT,INSERT,UPDATE,DELETE')
       or has_function_privilege(reader,'studio_private.near_cabinet(int,int,float8,float8)','EXECUTE')
       or not has_function_privilege(reader,'public.studio_arcade(uuid,int,int)','EXECUTE') then
      raise exception 'Unexpected golf privileges for %',reader;
    end if;
  end loop;
  if not (select relrowsecurity from pg_class where oid='public.studio_arcade_scores'::regclass)
    then raise exception 'Missing rankings RLS'; end if;
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    values(actor,'QA '||actor,false,'{}',0,0,3,0,0,clock_timestamp());
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),actor);
  perform set_config('studio.golf_token',token::text,true);
  perform set_config('studio.golf_actor',actor::text,true);
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.golf_token')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  guest public.studio_players;
  spot record;
begin

  guest := public.studio_sync(token,1007,-14.5,-10.5,0,0,outfit,p_dance=>2);
  if guest.room<>1007 or guest.x<>-14.5 or guest.z<>-10.5 or guest.dance<>2 then
    raise exception 'Golf arrival failed';
  end if;
  guest := public.studio_sync(token,1007,14.5,10.5,0,0,outfit);
  if guest.x<>14.5 or guest.z<>10.5 or guest.dance<>0 then raise exception 'Golf movement failed'; end if;
  for spot in select * from (values
    (1007,-14.501,0,0),(1007,14.501,0,0),(1007,0,-10.501,0),(1007,0,10.501,0),
    (1007,-3.75,2.3,-1),(1007,3.75,2.3,1),(1008,0,0,0),(1006,14.5,0,0),(1004,0,10.5,0)
  ) invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(token,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid position accepted %',spot;
    exception when invalid_parameter_value then null; end;
  end loop;
  for spot in select * from (values
    (1006,0,-.2),(1004,0,-.2),(1007,-1.651,-.2),(1007,1.651,9.1),
    (1007,-6.749,-.2),(1007,10.051,9.1),(1007,0,-1.151),(1007,0,.751),
    (1007,-8.4,8.149),(1007,8.4,10.051)
  ) invalid(room,x,z) loop
    guest := public.studio_sync(token,spot.room,spot.x,spot.z,0,0,outfit,p_dance=>1-guest.dance);
    begin
      perform public.studio_arcade(token,5,null);
      raise exception 'Started away from the tee %',spot;
    exception when insufficient_privilege then null; end;
  end loop;
  guest := public.studio_sync(token,1007,-10.05,-1.15,0,0,outfit,p_dance=>3);
  begin
    perform public.studio_arcade(token,5,42);
    raise exception 'Finished without a start';
  exception when insufficient_privilege then null; end;
  begin
    perform public.studio_arcade(token,6,null);
    raise exception 'Unknown game accepted';
  exception when invalid_parameter_value then null; end;
  perform public.studio_arcade(token,5,null);
  if not exists(select from public.studio_players where id=guest.id and arcade=5 and dance=0) then
    raise exception 'Golf marker missing';
  end if;
  guest := public.studio_sync(token,1007,10.05,10.05,0,0,outfit,p_dance=>2);
  if guest.arcade<>5 then raise exception 'Lost marker on far boundary'; end if;
  begin
    perform public.studio_arcade(token,5,45);
    raise exception 'Completed too quickly';
  exception when invalid_parameter_value then null; end;
  guest := public.studio_sync(token,1007,10.051,9.1,0,0,outfit);
  if guest.arcade<>0 then raise exception 'Still playing away from tee'; end if;
  perform set_config('studio.golf_outfit',outfit::text,true);
end $$;
reset role;

-- Six holes at one to ten strokes each. Higher scores represent fewer strokes.
do $$
declare
  actor uuid := current_setting('studio.golf_actor')::uuid;
  token uuid := current_setting('studio.golf_token')::uuid;
  outfit jsonb := current_setting('studio.golf_outfit')::jsonb;
  guest public.studio_players;
  sample record;
  score_id uuid;
begin
  for sample in select * from (values
    (-8.4,-.2,1,1),(0,-.2,38,38),(8.4,-.2,31,38),
    (-8.4,9.1,40,40),(0,9.1,55,55),(8.4,9.1,45,55)
  ) s(x,z,score,best) loop
    guest := public.studio_sync(token,1007,sample.x,sample.z,0,0,outfit,p_dance=>1);
    if guest.x<>sample.x or guest.z<>sample.z then raise exception 'Missed tee %',sample; end if;
    update studio_private.sessions set arcade_started_at=null where player=actor;
    perform public.studio_arcade(token,5,null);
    update studio_private.sessions set arcade_started_at=clock_timestamp()-interval '6 seconds' where player=actor;
    begin
      perform public.studio_arcade(token,5,0);
      raise exception 'Over 60 strokes accepted';
    exception when invalid_parameter_value then null; end;
    begin
      perform public.studio_arcade(token,5,56);
      raise exception 'Under six strokes accepted';
    exception when invalid_parameter_value then null; end;
    if public.studio_arcade(token,5,sample.score)<>sample.best then raise exception 'Wrong best %',sample; end if;
    begin
      perform public.studio_arcade(token,5,sample.score);
      raise exception 'Accepted duplicate finish';
    exception when insufficient_privilege then null; end;
    if sample.score=1 then
      select arcade_ids[5] into score_id from studio_private.sessions where player=actor;
    end if;
  end loop;
  if not exists(select from public.studio_arcade_scores where id=score_id and game=5 and score=55) then
    raise exception 'Missing updated best';
  end if;
  guest := public.studio_sync(token,1006,0,2.3,0,0,outfit);
  perform public.studio_arcade(token,4,null);
  update studio_private.sessions set arcade_started_at=clock_timestamp()-interval '8 seconds' where player=actor;
  perform public.studio_arcade(token,4,300);
  if not exists(select from studio_private.sessions where player=actor and arcade_bests[5]=55
      and arcade_bests[4]=300 and arcade_ids[4]<>arcade_ids[5]) then
    raise exception 'Bowling and golf bests mixed';
  end if;
  guest := public.studio_sync(token,1007,0,9.1,0,0,outfit);
  perform public.studio_arcade(token,5,null);
  perform public.studio_arcade(token,0,null);
  if exists(select from public.studio_players where id=actor and arcade<>0) then
    raise exception 'Abandon left marker active';
  end if;
  insert into public.studio_arcade_scores(game,name,score,achieved_at)
    select 5,'QA '||i,i,clock_timestamp() from generate_series(1,20) i;
  -- A new session can enter the top 20 independently.
  perform public.studio_leave(token);
  token := gen_random_uuid();
  insert into public.studio_players(name,owner,look,room,x,z,yaw,seat,updated_at)
    values(guest.name,false,outfit,1007,0,9.1,0,0,clock_timestamp()) returning * into guest;
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),guest.id);
  perform public.studio_arcade(token,5,null);
  update studio_private.sessions set arcade_started_at=clock_timestamp()-interval '6 seconds' where player=guest.id;
  if public.studio_arcade(token,5,51)<>51 then raise exception 'Previous session best inherited'; end if;
  if (select count(*) from public.studio_arcade_scores where game=5)<>20 then raise exception 'Invalid rank limit'; end if;
end $$;
set local role authenticated;
do $$
begin
  if not exists(select from public.studio_arcade_scores where name='QA '||current_setting('studio.golf_actor')
                and score=55 and game=5) then raise exception 'Leaderboard missing'; end if;
end $$;
reset role;
rollback;
