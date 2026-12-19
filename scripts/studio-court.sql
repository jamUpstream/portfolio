-- Run as postgres. Use a temporary session so a full roster can still be tested.
begin;

do $$
declare
  actor uuid := gen_random_uuid();
  token uuid := gen_random_uuid();
  reader text;
begin
  foreach reader in array array['anon','authenticated'] loop
    if not has_function_privilege(reader,'public.studio_sync(uuid,int,float8,float8,float8,int,jsonb,uuid,boolean,int)','EXECUTE')
       or has_table_privilege(reader,'public.studio_players','INSERT,UPDATE,DELETE')
       or has_table_privilege(reader,'studio_private.sessions','SELECT,INSERT,UPDATE,DELETE') then
      raise exception 'Incorrect court privileges for %', reader;
    end if;
  end loop;
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    values(actor,'QA '||actor,false,'{}',0,0,3,0,0,clock_timestamp());
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),actor);
  perform set_config('studio.court_token',token::text,true);
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.court_token')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  guest public.studio_players;
  spot record;
begin
  -- Alternate dances to avoid the duplicate-position filter hiding a move.
  for spot in select * from (values
    (1001,-8.5,-4,8),(1001,8.5,4,0),(1001,0,1.7,4),
    (1001,-3.5,.1,2),(1001,3.5,.1,1),(1000,8.5,-4,7),
    (1,-5.5,4,0),(0,2.85,7.15,3),(1001,0,0,0)
  ) valid(room,x,z,dance) loop
    guest := public.studio_sync(token,spot.room,spot.x,spot.z,0,0,outfit,p_dance=>spot.dance);
    if guest.room<>spot.room or guest.x<>spot.x::float8 or guest.z<>spot.z::float8
       or guest.seat<>0 or guest.dance<>spot.dance or guest.look<>outfit then
      raise exception 'Unexpected position, dance or appearance at %',spot;
    end if;
  end loop;

  -- Test plausible bench positions from both other room types on the court.
  for spot in select * from (values
    (1001,-8.501,0,0),(1001,8.501,0,0),(1001,0,-4.001,0),(1001,0,4.001,0),
    (1001,-3.75,2.58,-1),(1001,3.75,2.58,1),(1001,1.7,2.58,1),(1001,-7.1,2.58,-4),
    (1002,0,0,0),(-1,0,0,0),(1,5.501,0,0),(1000,0,4.001,0),(0,0,7.151,0)
  ) invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(token,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid court or legacy position accepted %',spot;
    exception when invalid_parameter_value then
      if sqlerrm<>'Invalid studio position' then raise; end if;
    end;
  end loop;
end $$;

rollback;
