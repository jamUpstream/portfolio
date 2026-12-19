-- Run as postgres. Guest movements and active game markers all roll back.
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
      raise exception 'Unexpected trophy privileges for %',reader;
    end if;
  end loop;
  if not (select relrowsecurity from pg_class where oid='public.studio_arcade_scores'::regclass)
    then raise exception 'Missing rankings RLS'; end if;
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    values(actor,'QA '||actor,false,'{}',0,0,3,0,0,clock_timestamp());
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),actor);
  perform set_config('studio.trophy_token',token::text,true);
  perform set_config('studio.trophy_actor',actor::text,true);
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.trophy_token')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  guest public.studio_players;
  spot record;
begin

  -- Walking out of an active golf session clears its marker.
  perform public.studio_sync(token,1007,0,9.1,0,0,outfit);
  perform public.studio_arcade(token,5,null);
  guest := public.studio_sync(token,1008,6.5,4,0,0,outfit,p_dance=>2);
  if guest.room<>1008 or guest.x<>6.5 or guest.z<>4 or guest.dance<>2 or guest.arcade<>0 then
    raise exception 'Trophy Room arrival failed';
  end if;
  guest := public.studio_sync(token,1008,-6.5,-4,0,0,outfit);
  if guest.x<>-6.5 or guest.z<>-4 or guest.dance<>0 then raise exception 'Trophy Room movement failed'; end if;
  for spot in select * from (values
    (1008,-6.501,0,0),(1008,6.501,0,0),(1008,0,-4.001,0),(1008,0,4.001,0),
    (1008,-3.75,2.3,-1),(1008,3.75,2.3,1),(1009,0,0,0),(1006,6.5,0,0)
  ) invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(token,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid position accepted %',spot;
    exception when invalid_parameter_value then null; end;
  end loop;
  -- A visitor in the gallery can read rankings but cannot play at the same coordinates.
  for spot in select * from (values
    (1,-3.4,-1),(2,0,-1),(3,3.4,-1),(4,0,2.3),(5,0,-.2)
  ) games(game,x,z) loop
    guest := public.studio_sync(token,1008,spot.x,spot.z,0,0,outfit,p_dance=>1-guest.dance);
    begin
      perform public.studio_arcade(token,spot.game,null);
      raise exception 'Started game in the gallery %',spot;
    exception when insufficient_privilege then null; end;
  end loop;
  perform 1 from public.studio_arcade_scores limit 1;
end $$;
reset role;

set local role authenticated;
do $$
declare
  token uuid := current_setting('studio.trophy_token')::uuid;
  guest public.studio_players;
begin
  select * into strict guest from public.studio_players where id=current_setting('studio.trophy_actor')::uuid;
  if guest.room<>1008 or guest.seat<>0 or guest.arcade<>0 then raise exception 'Missing visitor'; end if;
  guest := public.studio_sync(token,1007,-14.5,0,0,0,guest.look);
  if guest.room<>1007 or guest.x<>-14.5 then raise exception 'Garden return failed'; end if;
end $$;
reset role;
rollback;
