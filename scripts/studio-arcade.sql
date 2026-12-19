-- Run as postgres. Keep QA sessions and leaderboard writes inside this rollback.
begin;
do $$
declare
  actor uuid := gen_random_uuid();
  token uuid := gen_random_uuid();
  reader text;
begin
  perform pg_advisory_xact_lock(738915,1);
  foreach reader in array array['anon','authenticated'] loop
    if not has_table_privilege(reader,'public.studio_arcade_scores','select')
       or has_table_privilege(reader,'public.studio_arcade_scores','insert,update,delete,truncate')
       or has_table_privilege(reader,'studio_private.sessions','select,update')
       or not has_function_privilege(reader,'public.studio_arcade(uuid,int,int)','execute') then
      raise exception 'Unexpected arcade privileges for %',reader;
    end if;
  end loop;
  if not (select relrowsecurity from pg_class where oid='public.studio_arcade_scores'::regclass)
     then raise exception 'Missing arcade RLS'; end if;
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    values(actor,'QA '||actor,false,'{}',0,0,3,0,0,clock_timestamp());
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),actor);
  perform set_config('studio.arcade_token',token::text,true);
  perform set_config('studio.arcade_actor',actor::text,true);
  delete from public.studio_arcade_scores;
end $$;
set local role anon;
do $$
declare
  token uuid := current_setting('studio.arcade_token')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  guest public.studio_players;
  spot record;
begin
  begin
    perform public.studio_arcade(gen_random_uuid(),1,null);
    raise exception 'Unregistered guest accepted';
  exception when invalid_authorization_specification then null; end;
  guest := public.studio_sync(token,1004,-5.5,-4,0,0,outfit,p_dance=>2);
  if guest.room<>1004 or guest.x<>-5.5 or guest.z<>-4 or guest.dance<>2 or guest.arcade<>0 then
    raise exception 'Arcade arrival failed';
  end if;
  guest := public.studio_sync(token,1004,5.5,4,0,0,outfit);
  if guest.x<>5.5 or guest.z<>4 or guest.dance<>0 then raise exception 'Arcade movement failed'; end if;
  for spot in select * from (values
    (1004,-5.501,0,0),(1004,5.501,0,0),(1004,0,-4.001,0),(1004,0,4.001,0),
    (1004,-3.75,2.3,-1),(1004,3.75,2.3,1),(1006,0,0,0)
  ) invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(token,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid position accepted %',spot;
    exception when invalid_parameter_value then null; end;
  end loop;
  for spot in select * from (values
    (1003,-3.4,-1),(1004,-4.901,-1),(1004,-1.899,-1),(1004,-3.4,-2.251),(1004,-3.4,-.149)
  ) invalid(room,x,z) loop
    guest := public.studio_sync(token,spot.room,spot.x,spot.z,0,0,outfit,p_dance=>1-guest.dance);
    begin
      perform public.studio_arcade(token,1,null);
      raise exception 'Started from too far away %',spot;
    exception when insufficient_privilege then null; end;
  end loop;
  guest := public.studio_sync(token,1004,-4.9,-2.25,0,0,outfit);
  begin
    perform public.studio_arcade(token,1,5);
    raise exception 'Finished without starting';
  exception when insufficient_privilege then null; end;
  if public.studio_arcade(token,1,null)<>0 then raise exception 'Start failed'; end if;
  if (select arcade from public.studio_players where id=guest.id)<>1 then raise exception 'Missing playing status'; end if;
  begin
    perform public.studio_arcade(token,1,null);
    raise exception 'Immediate repeat start accepted';
  exception when raise_exception then if sqlerrm<>'Wait before restarting' then raise; end if; end;
  for spot in select * from (values (null,null),(4,null),(0,1),(1,-1),(1,1000000)) invalid(game,score) loop
    begin
      perform public.studio_arcade(token,spot.game,spot.score);
      raise exception 'Invalid score accepted %',spot;
    exception when invalid_parameter_value then null; end;
  end loop;
  if public.studio_arcade(token,1,8)<>8 then raise exception 'First score failed'; end if;
  begin
    perform public.studio_arcade(token,1,8);
    raise exception 'Replay accepted';
  exception when insufficient_privilege then null; end;
  perform set_config('studio.arcade_outfit',outfit::text,true);
end $$;
reset role;

-- Simulate the passage of time without delaying the rollback.
do $$
declare
  token uuid := current_setting('studio.arcade_token')::uuid;
  actor uuid := current_setting('studio.arcade_actor')::uuid;
  outfit jsonb := current_setting('studio.arcade_outfit')::jsonb;
  guest public.studio_players;
  sample record;
begin
  for sample in select * from (values (1,5,8),(1,12,12),(2,3,3),(3,200,200),(3,1120,1120)) s(game,score,best) loop
    update studio_private.sessions set arcade_started_at=null where player=actor;
    update public.studio_players set x=(sample.game-2)*3.4,z=-.15 where id=actor;
    perform public.studio_arcade(token,sample.game,null);
    begin
      perform public.studio_arcade(token,sample.game,case when sample.game=3 then 599 else 100000 end);
      raise exception 'Implausible score accepted';
    exception when invalid_parameter_value then null; end;
    update studio_private.sessions set arcade_started_at=clock_timestamp()-interval '9 seconds' where player=actor;
    if public.studio_arcade(token,sample.game,sample.score)<>sample.best then raise exception 'Wrong best %',sample; end if;
  end loop;
  if (select count(*) from public.studio_arcade_scores)<>3 then raise exception 'Duplicated session best'; end if;
  perform public.studio_arcade(token,3,null);
  guest := public.studio_sync(token,1004,3.4,-2.251,0,0,outfit);
  if guest.arcade<>0 then raise exception 'Game active outside cabinet'; end if;
  update studio_private.sessions set arcade_started_at=null where player=actor;
  update public.studio_players set z=-1 where id=actor;
  perform public.studio_arcade(token,3,null);
  if public.studio_arcade(token,0,null)<>0 then raise exception 'Stop failed'; end if;
  if (select arcade from public.studio_players where id=actor)<>0 then raise exception 'Still playing after stop'; end if;
  insert into public.studio_arcade_scores(game,name,score,achieved_at)
    select 2,'QA '||i,i,clock_timestamp() from generate_series(1,20) i;
  update studio_private.sessions set arcade_started_at=null where player=actor;
  update public.studio_players set x=0 where id=actor;
  perform public.studio_arcade(token,2,null);
  update studio_private.sessions set arcade_started_at=clock_timestamp()-interval '10 seconds' where player=actor;
  perform public.studio_arcade(token,2,24);
  if (select count(*) from public.studio_arcade_scores where game=2)<>20 or
     (select min(score) from public.studio_arcade_scores where game=2)<>2 then raise exception 'Top 20 failed'; end if;
  perform public.studio_arcade(token,2,null);
  update public.studio_players set updated_at=clock_timestamp()-interval '31 seconds' where id=actor;
  begin
    perform public.studio_arcade(token,2,null);
    raise exception 'Stale guest accepted';
  exception when invalid_authorization_specification then null; end;
  guest := public.studio_sync(token,1004,0,-1,0,0,outfit);
  if guest.arcade<>0 then raise exception 'Disconnected game resumed'; end if;
  perform public.studio_leave(token);
  -- Another visitor may receive the same nickname but must not inherit the old best.
  insert into public.studio_players(name,owner,look,room,x,z,yaw,seat,updated_at)
    values(guest.name,false,outfit,1004,0,-1,0,0,clock_timestamp()) returning * into guest;
  token := gen_random_uuid();
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),guest.id);
  perform public.studio_arcade(token,2,null);
  if public.studio_arcade(token,2,10)<>10 then raise exception 'Reused name inherited best'; end if;
  if (select count(*) from public.studio_arcade_scores where name=guest.name and game=2)<>2 then
    raise exception 'Another guest overwrote an earlier score';
  end if;
end $$;
set local role authenticated;
do $$
begin
  if not exists(select from public.studio_arcade_scores where name='QA '||current_setting('studio.arcade_actor')
                and score=24 and game=2) then raise exception 'Leaderboard missing'; end if;
end $$;
reset role;
rollback;
