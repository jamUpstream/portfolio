-- Rehearse in an empty Party Room. Nothing in this transaction persists.
begin;

do $$
declare
  reader text;
begin
  perform pg_advisory_xact_lock(738915,1);
  foreach reader in array array['anon','authenticated'] loop
    if not has_function_privilege(reader,'public.studio_sync(uuid,int,float8,float8,float8,int,jsonb,uuid,boolean,int)','EXECUTE')
      or has_table_privilege(reader,'public.studio_players','UPDATE,INSERT,DELETE')
      or has_table_privilege(reader,'studio_private.sessions','SELECT,UPDATE,DELETE,INSERT') then
      raise exception 'Incorrect Party Room privileges for %',reader;
    end if;
  end loop;
end $$;

set local role anon;
do $$
declare
  a uuid := gen_random_uuid();
  b uuid := gen_random_uuid();
  outfit jsonb := '{"hair":2,"hat":2,"top":2,"glasses":1,"bag":0,"skin":4,"hairColor":4,"hatColor":7,"shirt":7,"pants":7,"shoes":7}';
  guest public.studio_players;
  peer public.studio_players;
  spot record;
begin
  -- Enter from either side of the floor. Dance and wardrobe survive the join.
  guest := public.studio_sync(a,1000,-8.5,0,0,0,outfit,p_join=>true,p_dance=>5);
  peer := public.studio_sync(b,1000,8.5,0,0,0,outfit,p_join=>true);
  if guest.room<>1000 or guest.x<>-8.5 or guest.dance<>5 or guest.look<>outfit or peer.x<>8.5 then
    raise exception 'Party Room entry failed';
  end if;

  for spot in select * from (values
    (1008,0,0,0), (1000,8.501,0,0), (1000,-8.501,0,0), (1000,0,4.01,0),
    (1000,0,-4.01,0), (1000,7.1,2.58,5), (1000,-7.1,2.58,-5),
    (1000,6.14,2.58,4), (1000,1.7,1.84,1), (1000,-1.7,3.46,-1),
    (0,3.75,2.58,1), (1,5.501,2.58,0), (1,3.75,2.58,2), (999,1.7,2.58,1)
  ) as invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(a,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid room, position or seat accepted %',spot;
    exception when invalid_parameter_value then null; end;
  end loop;

  -- Check each named chair against its independent physical coordinate.
  for spot in select * from (values
    (-4,-7.1),(-3,-5.3),(-2,-3.5),(-1,-1.7),(1,1.7),(2,3.5),(3,5.3),(4,7.1)
  ) as chairs(seat,x) loop
    guest := public.studio_sync(a,1000,spot.x+.95,2.58,.5,spot.seat,outfit,p_dance=>3);
    if guest.seat<>spot.seat or abs(guest.x-spot.x)>1e-8 or guest.z<>3.4 or guest.yaw<>0 or guest.dance<>0 then
      raise exception 'Incorrect seated pose for %',spot;
    end if;
  end loop;

  peer := public.studio_sync(b,1000,5.3,2.58,0,3,outfit);
  if peer.seat<>3 or (select count(*) from public.studio_players
      where id in (guest.id,peer.id) and room=1000 and seat in (3,4))<>2 then
    raise exception 'Adjacent Party Room seats not visible together';
  end if;
  peer := public.studio_sync(b,1000,7.1,2.58,0,4,outfit);
  if peer.seat<>0 then raise exception 'A shared seat was double booked'; end if;
  perform public.studio_leave(a);
  peer := public.studio_sync(b,1000,7.1,2.58,0,4,outfit);
  if peer.seat<>4 then raise exception 'Leaving did not release the chair'; end if;
  peer := public.studio_sync(b,1000,7.1,2.58,0,0,outfit,p_dance=>2);
  if peer.seat<>0 or peer.dance<>2 then raise exception 'Standing did not restore dance'; end if;
  peer := public.studio_sync(b,999,3.75,2.58,0,1,outfit);
  if peer.seat<>1 or peer.x<>3.75 or peer.dance<>0 then raise exception 'Studio seat changed'; end if;
  perform public.studio_leave(b);
end $$;
rollback;
