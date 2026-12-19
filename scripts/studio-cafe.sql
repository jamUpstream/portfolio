-- Run as postgres. The two temporary guests and all actions roll back.
begin;

do $$
declare
  reader text;
  actor uuid;
  token uuid;
begin
  perform pg_advisory_xact_lock(738915,1);
  foreach reader in array array['anon','authenticated'] loop
    if not has_function_privilege(reader,'public.studio_sync(uuid,int,float8,float8,float8,int,jsonb,uuid,boolean,int)','EXECUTE')
       or has_table_privilege(reader,'public.studio_players','INSERT,UPDATE,DELETE')
       or has_table_privilege(reader,'studio_private.sessions','SELECT,INSERT,UPDATE,DELETE') then
      raise exception 'Incorrect cafe privileges for %', reader;
    end if;
    actor := gen_random_uuid();
    token := gen_random_uuid();
    insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
      values(actor,'QA '||actor,false,'{}',0,0,3,0,0,clock_timestamp());
    insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),actor);
    perform set_config('studio.cafe_'||reader,token::text,true);
  end loop;
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.cafe_anon')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  guest public.studio_players;
  spot record;
  edge numeric;
begin
  guest := public.studio_sync(token,1002,-5.5,-4,0,0,outfit,p_dance=>4);
  if guest.room<>1002 or guest.x<>-5.5 or guest.z<>-4 or guest.dance<>4 or guest.look<>outfit then
    raise exception 'Cafe arrival failed';
  end if;
  guest := public.studio_sync(token,1002,5.5,4,0,0,outfit);
  if guest.x<>5.5 or guest.z<>4 or guest.dance<>0 then raise exception 'Cafe movement failed'; end if;

  for spot in select * from (values
    (1002,-5.501,0,0),(1002,5.501,0,0),(1002,0,-4.001,0),(1002,0,4.001,0),
    (1002,-3.8,2.3,-3),(1002,3.8,2.3,3),(1002,1.6,1.849,1),(1002,-1.6,3.451,-1),
    (1002,4.701,2.3,2),(1002,-4.701,2.3,-2),(1002,.699,2.3,1),(1002,-.699,2.3,-1),
    (1002,-1.6,2.3,1),(1002,1.6,2.3,2),(1003,0,0,0),(1001,3.8,2.3,2),(1,3.8,2.3,2)
  ) invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(token,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid room, position or seat accepted %',spot;
    exception when invalid_parameter_value then
      if sqlerrm<>'Invalid studio position' then raise; end if;
    end;
  end loop;

  -- Test the exact outer and inner reach of all four chairs.
  foreach edge in array array[-.90,.90] loop
    for spot in select * from (values (-2,-3.8),(-1,-1.6),(1,1.6),(2,3.8)) chairs(seat,x) loop
      guest := public.studio_sync(token,1002,spot.x+edge,case when edge<0 then 1.85 else 3.45 end,
        .7,spot.seat,outfit,p_dance=>5);
      if guest.seat<>spot.seat or guest.x<>spot.x::float8 or guest.z<>3.4 or guest.yaw<>0 or guest.dance<>0 then
        raise exception 'Incorrect cafe chair position for % at %',spot,edge;
      end if;
    end loop;
  end loop;
end $$;

set local role authenticated;
do $$
declare
  token uuid := current_setting('studio.cafe_authenticated')::uuid;
  first_guest uuid := current_setting('studio.cafe_anon')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  peer public.studio_players;
begin
  peer := public.studio_sync(token,1002,1.6,2.3,0,1,outfit);
  if peer.seat<>1 then raise exception 'Adjacent chair unavailable'; end if;
  peer := public.studio_sync(token,1002,3.8,3.4,0,2,outfit);
  if peer.seat<>0 or peer.z>2.77 then raise exception 'Cafe chair double booked'; end if;
  perform public.studio_leave(first_guest);
  peer := public.studio_sync(token,1002,3.8,2.3,0,2,outfit);
  if peer.seat<>2 then raise exception 'Cafe chair not released'; end if;
  peer := public.studio_sync(token,1002,3.8,2.3,0,0,outfit,p_dance=>6);
  if peer.seat<>0 or peer.dance<>6 then raise exception 'Cafe standing failed'; end if;
end $$;

rollback;
