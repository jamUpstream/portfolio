-- Entire fixture rolls back. Only test guests use the reserved room number.
begin;
do $$
declare
  actor text;
begin
  perform pg_advisory_xact_lock(738915,1);
  if (select count(*) from pg_proc where pronamespace='public'::regnamespace and proname='studio_sync')<>1 then
    raise exception 'Ambiguous public sync signature';
  end if;
  foreach actor in array array['anon','authenticated'] loop
    if not has_function_privilege(actor,'public.studio_sync(uuid,int,float8,float8,float8,int,jsonb,uuid,boolean,int)','EXECUTE')
      or not has_column_privilege(actor,'public.studio_players','dance','SELECT')
      or has_column_privilege(actor,'public.studio_players','dance','UPDATE,INSERT')
      or has_table_privilege(actor,'studio_private.sessions','SELECT,UPDATE,DELETE,INSERT') then
      raise exception 'Incorrect dance permissions for %',actor;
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
  n integer;
begin
  -- Existing nine-argument and seven-argument clients remain compatible.
  guest := public.studio_sync(a,999,-3.75,2.58,0,0,outfit,null,true);
  if guest.dance is distinct from 0 then raise exception 'Old clients must stand idle'; end if;
  peer := public.studio_sync(b,999,0,0,0,0,outfit,p_join=>true,p_dance=>8);
  if peer.dance is distinct from 8 then raise exception 'Dance missing on join'; end if;

  -- Changes must survive even when updates are inside the movement debounce.
  for n in 1..8 loop
    guest := public.studio_sync(a,999,-3.75,2.58,0,0,outfit,p_dance=>n);
    if guest.dance is distinct from n or guest.look is distinct from outfit
      or (select dance from public.studio_players where id=guest.id) is distinct from n then
      raise exception 'Dance % lost or outfit changed',n;
    end if;
  end loop;
  guest := public.studio_sync(a,999,-3.75,2.58,0,0,outfit,p_dance=>0);
  if guest.dance is distinct from 0 then raise exception 'Stop ignored'; end if;

  foreach n in array array[-1,9,null] loop
    begin
      perform public.studio_sync(a,999,-3.75,2.58,0,0,outfit,p_dance=>n);
      raise exception 'Invalid dance % accepted',n;
    exception when invalid_parameter_value then null; end;
  end loop;
  begin
    perform public.studio_sync(peer.id,999,0,0,0,0,outfit,p_dance=>2);
    raise exception 'Public player id accepted as dance token';
  exception when invalid_authorization_specification then null; end;
  if (select dance from public.studio_players where id=peer.id) is distinct from 8 then
    raise exception 'Peer dance changed';
  end if;

  guest := public.studio_sync(a,999,-3.75,2.58,0,0,outfit,p_dance=>4);
  guest := public.studio_sync(a,999,-3.75,2.58,0,-1,outfit,p_dance=>4);
  if guest.seat<>-1 or guest.dance is distinct from 0 then raise exception 'Sitting did not stop dance'; end if;
  peer := public.studio_sync(b,999,-3.75,2.58,0,-1,outfit);
  if peer.seat<>0 or peer.dance is distinct from 0 then raise exception 'Legacy seat collision failed'; end if;
  guest := public.studio_sync(a,999,-3.75,2.58,0,0,outfit,p_dance=>5);
  if guest.seat<>0 or guest.dance is distinct from 5 then raise exception 'Standing did not restore dancing'; end if;
  guest := public.studio_sync(a,0,0,0,0,0,outfit);
  if guest.room<>0 or guest.dance is distinct from 0 then raise exception 'Travel did not stop dance'; end if;
  perform public.studio_leave(a);
  perform public.studio_leave(b);
  begin
    perform public.studio_sync(a,0,0,0,0,0,outfit,p_dance=>4);
    raise exception 'Expired token accepted';
  exception when invalid_authorization_specification then null; end;
end $$;
rollback;
