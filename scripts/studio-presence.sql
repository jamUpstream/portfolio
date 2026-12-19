-- Run as postgres against a test or hosted portfolio project. No rows survive this test.
begin;
do $$
declare
  administrator uuid := (select user_id from public.admins limit 1);
begin
  if administrator is null then raise exception 'An administrator is required to verify the owner handoff'; end if;
  perform set_config('request.jwt.claim.sub',administrator::text,true);
  perform set_config('studio.test_look','{"hair":2,"hat":2,"top":2,"glasses":1,"bag":0,"skin":4,"hairColor":4,"hatColor":7,"shirt":7,"pants":7,"shoes":7}',true);
  perform set_config('studio.test_token',gen_random_uuid()::text,true);
end $$;

set local role authenticated;
do $$
begin
  perform set_config('studio.test_ticket',public.studio_owner_ticket()::text,true);
  perform set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
  begin
    perform public.studio_owner_ticket();
    raise exception 'Non-admin minted a ticket';
  exception when insufficient_privilege then null;
  end;
end $$;

set local role anon;
do $$
declare
  a uuid := current_setting('studio.test_token')::uuid;
  b uuid := gen_random_uuid();
  ticket uuid := current_setting('studio.test_ticket')::uuid;
  look jsonb := current_setting('studio.test_look')::jsonb;
  first_guest public.studio_players;
  second_guest public.studio_players;
  james public.studio_players;
begin
  begin
    perform public.studio_owner_ticket();
    raise exception 'Guest minted a ticket';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from studio_private.sessions;
    raise exception 'Guest read private sessions';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.studio_sync(a,0,0,2.58,0,0,look,gen_random_uuid(),true);
    raise exception 'Forged owner ticket accepted';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.studio_sync(a,0,0,2.58,0,0,look || '{"shirt":8}',null,true);
    raise exception 'Invalid outfit accepted';
  exception when invalid_parameter_value then null;
  end;
  first_guest := public.studio_sync(a,1,-3.75,2.58,0,0,look,null,true);
  second_guest := public.studio_sync(b,1,-3.75,2.58,0,0,look,null,true);
  if first_guest.owner or first_guest.id=a or first_guest.name=second_guest.name then
    raise exception 'Guest identity failure';
  end if;
  begin
    update public.studio_players set owner=true where id=first_guest.id;
    raise exception 'Guest wrote directly to public players';
  exception when insufficient_privilege then null;
  end;
  perform public.studio_leave(first_guest.id);
  if not exists (select from public.studio_players where id=first_guest.id) then
    raise exception 'A public id revoked a private session';
  end if;
  first_guest := public.studio_sync(a,1,-3.75,2.58,0,-1,look);
  second_guest := public.studio_sync(b,1,-3.75,2.58,0,-1,look);
  if first_guest.seat<>-1 or second_guest.seat<>0 then raise exception 'Seat collision'; end if;
  perform public.studio_leave(a);
  second_guest := public.studio_sync(b,1,-3.75,2.58,0,-1,look);
  if second_guest.seat<>-1 then raise exception 'Seat not released on leave'; end if;
  james := public.studio_sync(a,0,0,2.58,0,0,look,ticket,true);
  if not james.owner or james.name<>'James Tercenio' then raise exception 'Owner verification failed'; end if;
  begin
    perform public.studio_sync(gen_random_uuid(),0,0,2.58,0,0,look,ticket,true);
    raise exception 'Ticket replay accepted';
  exception when insufficient_privilege then null;
  end;
  perform set_config('studio.test_guest',second_guest.id::text,true);
end $$;

reset role;
do $$
begin
  if not exists (
    select 1 from public.studio_players p where p.owner and p.look = coalesce(
      (select studio_avatar from public.site_settings where id=1),
      '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}'::jsonb)
  ) then raise exception 'Owner look diverged from CMS'; end if;
  update public.studio_players set updated_at=now()-interval '31 seconds' where id=current_setting('studio.test_guest')::uuid;
end $$;
set local role anon;
do $$
begin
  if exists (select from public.studio_players where id=current_setting('studio.test_guest')::uuid) then
    raise exception 'RLS exposed an expired guest';
  end if;
end $$;
rollback;
