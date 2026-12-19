begin;

-- Only the visible avatar state is published. Capabilities and administrator
-- associations stay out of the Data API, change events and public identifiers.
create schema studio_private;
revoke all on schema studio_private from public, anon, authenticated;
grant usage on schema studio_private to anon, authenticated;

create table public.studio_players (
  id uuid primary key default gen_random_uuid(),
  name text unique not null,
  owner boolean not null,
  look jsonb not null,
  room integer not null,
  x double precision not null,
  z double precision not null,
  yaw double precision not null,
  seat integer not null check (seat in (-1,0,1)),
  updated_at timestamptz not null
);
create unique index studio_one_owner on public.studio_players(owner) where owner;
create unique index studio_one_seat on public.studio_players(room,seat) where seat<>0;
alter table public.studio_players enable row level security;
revoke all on public.studio_players from public, anon, authenticated;
grant select on public.studio_players to anon, authenticated;
create policy "Visible while connected" on public.studio_players for select to anon, authenticated
  using (updated_at > now() - interval '30 seconds');
alter publication supabase_realtime add table public.studio_players;

create table studio_private.sessions (
  token_hash bytea primary key,
  player uuid unique not null references public.studio_players on delete cascade,
  administrator uuid references public.admins on delete cascade
);
create table studio_private.tickets (
  ticket uuid primary key default gen_random_uuid(),
  administrator uuid unique not null references public.admins on delete cascade,
  expires_at timestamptz not null
);
alter table studio_private.sessions enable row level security;
alter table studio_private.tickets enable row level security;
revoke all on studio_private.sessions, studio_private.tickets from public, anon, authenticated;

create function studio_private.issue_ticket() returns uuid
language plpgsql security definer set search_path='' as $$
declare
  admin_id uuid := auth.uid();
  issued uuid;
begin
  if not exists (select from public.admins where user_id=admin_id) then
    raise insufficient_privilege using message='Administrator access required';
  end if;
  insert into studio_private.tickets(administrator,expires_at)
  values (admin_id,clock_timestamp()+interval '60 seconds')
  on conflict (administrator) do update set ticket=gen_random_uuid(), expires_at=excluded.expires_at
  returning ticket into issued;
  return issued;
end $$;

create function studio_private.sync_player(
  p_token uuid, p_room int, p_x float8, p_z float8, p_yaw float8, p_seat int,
  p_look jsonb, p_ticket uuid, p_join boolean
) returns public.studio_players
language plpgsql security definer set search_path='' as $$
declare
  actor public.studio_players;
  admin_id uuid;
  digest bytea := sha256(uuid_send(p_token));
  stamp timestamptz;
  outfit jsonb := p_look;
  choices constant jsonb := '{"hair":3,"hat":3,"top":3,"glasses":2,"bag":2,"skin":6,"hairColor":6,"hatColor":8,"shirt":8,"pants":8,"shoes":8}';
  names constant text[] := array[
    'Cache Me Outside','Pixel Pickle','Ctrl Alt Delight','Byte Buddy',
    'CSS Capybara','Kernel Pop','Figma Fig','Noodle Loop',
    'Boolean Bean','Doodle Bug','WiFi Waffle','Mango Merge',
    'Toast Malone','Tab Hoarder','Button Mushroom','Pixel Pusit',
    'Adobo Debugger','Pancit Panic','Halo Halo World','Buko Buffer',
    'Git Happens','Null Potato','Tiny Tarsier','Coffee Commit'
  ];
begin
  if p_token is null or p_join is null or p_room is null or p_room not between 0 and 999
     or p_seat is null or p_seat not in (-1,0,1)
     or p_x is null or p_x not between -5.5 and 5.5
     or p_z is null or p_z not between -4 and 4
     or p_yaw is null or p_yaw not between -1000000 and 1000000
     or (p_seat<>0 and (p_room=0 or abs(p_x-3.75*p_seat)>1.25 or p_z not between 1.85 and 3.45)) then
    raise invalid_parameter_value using message='Invalid studio position';
  end if;

  -- The roster is small. Serialize allocation, departure and bench changes,
  -- including two clients that request the last spot in the same instant.
  perform pg_advisory_xact_lock(738915,1);
  stamp := clock_timestamp();
  delete from studio_private.tickets where expires_at<=stamp;
  delete from public.studio_players p where p.updated_at<=stamp-interval '2 minutes'
    or not exists (select from studio_private.sessions s where s.player=p.id);
  update public.studio_players set seat=0 where seat<>0 and updated_at<=stamp-interval '30 seconds';

  select p.* into actor from public.studio_players p
    join studio_private.sessions s on p.id=s.player where s.token_hash=digest;
  if p_ticket is not null then
    if not p_join or actor.id is not null then
      raise insufficient_privilege using message='Owner handoff requires a new session';
    end if;
    delete from studio_private.tickets where ticket=p_ticket and expires_at>stamp
      returning administrator into admin_id;
    if admin_id is null then raise insufficient_privilege using message='Invalid or expired owner ticket'; end if;
    delete from public.studio_players where owner;
    actor.owner := true;
    actor.name := 'James Tercenio';
  elsif actor.id is null then
    if not p_join then raise invalid_authorization_specification using message='Studio session not found'; end if;
    actor.owner := false;
    select candidate into actor.name from unnest(names) candidate
      where not exists (select from public.studio_players p where p.name=candidate)
      order by random() limit 1;
    if actor.name is null then
      -- Prefer an active guest over a disconnected guest's reserved nickname.
      delete from public.studio_players where id=(
        select p.id from public.studio_players p where not p.owner and p.updated_at<=stamp-interval '30 seconds'
        order by p.updated_at limit 1
      ) returning name into actor.name;
      if actor.name is null then raise too_many_connections using message='Studio full'; end if;
    end if;
  elsif actor.room=p_room and actor.seat=p_seat and actor.updated_at>stamp-interval '65 milliseconds' then
    return actor;
  end if;

  if actor.owner then
    outfit := coalesce((select studio_avatar from public.site_settings where id=1),
      '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}'::jsonb);
  end if;
  if jsonb_typeof(outfit) is distinct from 'object' or octet_length(outfit::text)>256 then
    raise invalid_parameter_value using message='Invalid studio outfit';
  end if;
  if outfit - array(select jsonb_object_keys(choices)) <> '{}'::jsonb or exists (
    select from jsonb_each_text(choices) c
    where jsonb_typeof(outfit->c.key) is distinct from 'number'
      or not (outfit->>c.key ~ '^[0-9]$') or outfit->>c.key >= c.value
  ) then raise invalid_parameter_value using message='Invalid studio outfit'; end if;

  if p_seat<>0 then
    if exists (select from public.studio_players p where p.room=p_room and p.seat=p_seat
        and p.id is distinct from actor.id) then
      p_seat := 0;
      p_z := least(p_z,2.77);
    else
      p_x := 3.75*p_seat;
      p_z := 3.4;
      p_yaw := 0;
    end if;
  end if;
  if actor.id is null then
    insert into public.studio_players(name,owner,look,room,x,z,yaw,seat,updated_at)
      values(actor.name,actor.owner,outfit,p_room,p_x,p_z,p_yaw,p_seat,stamp) returning * into actor;
    insert into studio_private.sessions(token_hash,player,administrator) values(digest,actor.id,admin_id);
  else
    update public.studio_players set look=outfit,room=p_room,x=p_x,z=p_z,yaw=p_yaw,seat=p_seat,
      updated_at=stamp where id=actor.id returning * into actor;
  end if;
  return actor;
end $$;

create function studio_private.leave_player(p_token uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
  perform pg_advisory_xact_lock(738915,1);
  delete from public.studio_players p using studio_private.sessions s
    where p.id=s.player and s.token_hash=sha256(uuid_send(p_token));
end $$;

create function public.studio_owner_ticket() returns uuid
language sql security invoker set search_path='' as $$select studio_private.issue_ticket()$$;

create function public.studio_sync(
  p_token uuid, p_room int, p_x float8, p_z float8, p_yaw float8, p_seat int, p_look jsonb,
  p_ticket uuid default null, p_join boolean default false
) returns public.studio_players
language sql security invoker set search_path='' as $$
  select studio_private.sync_player(p_token,p_room,p_x,p_z,p_yaw,p_seat,p_look,p_ticket,p_join)
$$;

create function public.studio_leave(p_token uuid) returns void
language sql security invoker set search_path='' as $$select studio_private.leave_player(p_token)$$;

revoke execute on function studio_private.issue_ticket, public.studio_owner_ticket,
  studio_private.sync_player, public.studio_sync, studio_private.leave_player, public.studio_leave
  from public, anon, authenticated;
grant execute on function studio_private.issue_ticket, public.studio_owner_ticket to authenticated;
grant execute on function studio_private.sync_player, public.studio_sync,
  studio_private.leave_player, public.studio_leave to anon, authenticated;

commit;
