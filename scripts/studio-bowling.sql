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
      raise exception 'Unexpected bowling privileges for %',reader;
    end if;
  end loop;
  if not (select relrowsecurity from pg_class where oid='public.studio_arcade_scores'::regclass)
    then raise exception 'Missing rankings RLS'; end if;
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    values(actor,'QA '||actor,false,'{}',0,0,3,0,0,clock_timestamp());
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),actor);
  perform set_config('studio.bowling_token',token::text,true);
  perform set_config('studio.bowling_actor',actor::text,true);
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.bowling_token')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  guest public.studio_players;
  spot record;
begin
  guest := public.studio_sync(token,1006,-5.5,-4,0,0,outfit,p_dance=>2);
  if guest.room<>1006 or guest.x<>-5.5 or guest.z<>-4 or guest.dance<>2 then
    raise exception 'Bowling arrival failed';
  end if;
  guest := public.studio_sync(token,1006,5.5,4,0,0,outfit);
  if guest.x<>5.5 or guest.z<>4 or guest.dance<>0 then raise exception 'Bowling movement failed'; end if;
  for spot in select * from (values
    (1006,-5.501,0,0),(1006,5.501,0,0),(1006,0,-4.001,0),(1006,0,4.001,0),
    (1006,-3.75,2.3,-1),(1006,3.75,2.3,1),(1008,0,0,0)
  ) invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(token,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid position accepted %',spot;
    exception when invalid_parameter_value then null; end;
  end loop;
  for spot in select * from (values
    (1005,0,2),(1004,5.5,-1),(1006,-1.551,2),(1006,1.551,2),(1006,0,1.649),(1006,0,3.551)
  ) invalid(room,x,z) loop
    guest := public.studio_sync(token,spot.room,spot.x,spot.z,0,0,outfit,p_dance=>1-guest.dance);
    begin
      perform public.studio_arcade(token,4,null);
      raise exception 'Started outside the bowling approach %',spot;
    exception when insufficient_privilege then null; end;
  end loop;
  guest := public.studio_sync(token,1006,-1.55,1.65,0,0,outfit,p_dance=>3);
  begin
    perform public.studio_arcade(token,4,200);
    raise exception 'Finished without a start';
  exception when insufficient_privilege then null; end;
  perform public.studio_arcade(token,4,null);
  if not exists(select from public.studio_players where id=guest.id and arcade=4 and dance=0) then
    raise exception 'Bowling marker missing';
  end if;
  guest := public.studio_sync(token,1006,1.55,3.55,0,0,outfit,p_dance=>2);
  if guest.arcade<>4 then raise exception 'Lost marker on far boundary'; end if;
  begin
    perform public.studio_arcade(token,4,120);
    raise exception 'Completed too quickly';
  exception when invalid_parameter_value then null; end;
  guest := public.studio_sync(token,1006,1.56,3.55,0,0,outfit);
  if guest.arcade<>0 then raise exception 'Still playing away from the lane'; end if;
  perform set_config('studio.bowling_outfit',outfit::text,true);
end $$;
reset role;

-- Simulate ten frames without sleeping or changing other players' clocks.
do $$
declare
  actor uuid := current_setting('studio.bowling_actor')::uuid;
  token uuid := current_setting('studio.bowling_token')::uuid;
  outfit jsonb := current_setting('studio.bowling_outfit')::jsonb;
  guest public.studio_players;
  sample record;
  score_id uuid;
begin
  guest := public.studio_sync(token,1006,0,2.3,0,0,outfit,p_dance=>1);
  for sample in select * from (values (0,0),(127,127),(60,127),(300,300)) s(score,best) loop
    update studio_private.sessions set arcade_started_at=null where player=actor;
    perform public.studio_arcade(token,4,null);
    update studio_private.sessions set arcade_started_at=clock_timestamp()-interval '8 seconds' where player=actor;
    begin
      perform public.studio_arcade(token,4,301);
      raise exception 'Above-perfect score accepted';
    exception when invalid_parameter_value then null; end;
    if public.studio_arcade(token,4,sample.score)<>sample.best then raise exception 'Wrong best %',sample; end if;
    begin
      perform public.studio_arcade(token,4,sample.score);
      raise exception 'Accepted duplicate finish';
    exception when insufficient_privilege then null; end;
    if sample.score=127 then
      select arcade_ids[4] into score_id from studio_private.sessions where player=actor;
    end if;
  end loop;
  if not exists(select from public.studio_arcade_scores where id=score_id and game=4 and score=300) then
    raise exception 'Missing updated best';
  end if;
  guest := public.studio_sync(token,1004,0,-1,0,0,outfit);
  perform public.studio_arcade(token,2,null);
  perform public.studio_arcade(token,2,2);
  if not exists(select from studio_private.sessions where player=actor and arcade_bests[4]=300
      and arcade_bests[2]=2 and arcade_ids[2]<>arcade_ids[4]) then
    raise exception 'Arcade and bowling bests mixed';
  end if;
  perform public.studio_leave(token);
  -- A new session with the same display name starts fresh.
  token := gen_random_uuid();
  insert into public.studio_players(name,owner,look,room,x,z,yaw,seat,updated_at)
    values(guest.name,false,outfit,1006,0,2.3,0,0,clock_timestamp()) returning * into guest;
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),guest.id);
  perform public.studio_arcade(token,4,null);
  update studio_private.sessions set arcade_started_at=clock_timestamp()-interval '10 seconds' where player=guest.id;
  if public.studio_arcade(token,4,201)<>201 then raise exception 'Previous session best inherited'; end if;
  if (select count(*) from public.studio_arcade_scores where name=guest.name and game=4)<>2 then
    raise exception 'New session overwrote a previous score';
  end if;
  insert into public.studio_arcade_scores(game,name,score,achieved_at)
    select 4,'QA '||i,i,clock_timestamp() from generate_series(1,20) i;
  perform public.studio_arcade(token,4,null);
  update studio_private.sessions set arcade_started_at=clock_timestamp()-interval '10 seconds' where player=guest.id;
  perform public.studio_arcade(token,4,235);
  if (select count(*) from public.studio_arcade_scores where game=4)<>20 then raise exception 'Invalid rank limit'; end if;
end $$;
set local role authenticated;
do $$
begin
  if not exists(select from public.studio_arcade_scores where name='QA '||current_setting('studio.bowling_actor')
                and score=300 and game=4) then raise exception 'Leaderboard missing'; end if;
end $$;
reset role;
rollback;
