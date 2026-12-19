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
      raise exception 'Incorrect terrace privileges for %', reader;
    end if;
  end loop;
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    values(actor,'QA '||actor,false,'{}',0,0,3,0,0,clock_timestamp());
  insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),actor);
  perform set_config('studio.terrace_token',token::text,true);
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.terrace_token')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  guest public.studio_players;
  spot record;
  move int := 0;
begin
  -- Alternate dances to ensure the 65 ms duplicate-update filter never hides a move.
  for spot in select * from (values
    (0,5.5,4),(0,-.9,4.001),(0,.9,5.049),(0,-2.85,5.05),(0,2.85,7.15),
    (0,0,4.5),(0,0,3.5),(1,5.5,4),(1000,-8.5,-4)
  ) valid(room,x,z) loop
    move := 1-move;
    guest := public.studio_sync(token,spot.room,spot.x,spot.z,0,0,outfit,p_dance=>move);
    if guest.room<>spot.room or guest.x<>spot.x::float8 or guest.z<>spot.z::float8
       or guest.dance<>move or guest.look<>outfit then
      raise exception 'Unexpected position or appearance at %',spot;
    end if;
  end loop;

  for spot in select * from (values
    (0,.901,4.001,0),(0,-.901,5.049,0),(0,2.851,5.05,0),(0,-2.851,7.15,0),
    (0,0,7.151,0),(0,0,-4.001,0),(0,0,5.5,1),(1,0,4.001,0),(1000,0,4.001,0)
  ) invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(token,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid terrace position accepted %',spot;
    exception when invalid_parameter_value then
      if sqlerrm<>'Invalid studio position' then raise; end if;
    end;
  end loop;
end $$;

rollback;
