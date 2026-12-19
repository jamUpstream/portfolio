begin;

-- This flag goes away with the presence token, including on studio_leave.
alter table studio_private.sessions add column guide_paused boolean not null default false;

-- Preserve the shared 15-second turns. Scope the empty-roster DELETE to the
-- singleton so retiring the guide also works with safe updates enabled.
create or replace function studio_private.advance_guide(guests uuid[], stamp timestamptz)
returns studio_private.guide_turn
language plpgsql security invoker set search_path='' as $$
declare
  turn studio_private.guide_turn;
  previous uuid;
begin
  if coalesce(cardinality(guests),0)=0 then
    delete from studio_private.guide_turn where singleton;
    return null;
  end if;
  select * into turn from studio_private.guide_turn;
  if turn.target=any(guests) then
    if (cardinality(guests)=1 and turn.deadline is null)
        or (cardinality(guests)>1 and turn.deadline>stamp) then
      return turn;
    end if;
  end if;
  if cardinality(guests)=1 then
    turn.target := guests[1];
    turn.deadline := null;
  else
    -- A second arrival starts a full turn for the existing solo guest.
    if turn.target is null or not (turn.target=any(guests)) or turn.deadline is not null then
      previous := turn.target;
      select id into turn.target from unnest(guests) id
        where id is distinct from previous order by random() limit 1;
    end if;
    turn.deadline := stamp+interval '15 seconds';
  end if;
  insert into studio_private.guide_turn(target,deadline) values(turn.target,turn.deadline)
    on conflict (singleton) do update set target=excluded.target, deadline=excluded.deadline;
  return turn;
end $$;

-- A null preference is a read. Only a live guest can change their own flag.
create function studio_private.guide_state(p_token uuid,p_paused boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  stamp timestamptz;
  actor uuid;
  paused boolean;
  owner_live boolean;
  guests uuid[];
  turn studio_private.guide_turn;
  outfit jsonb;
begin
  perform pg_advisory_xact_lock(738915,1);
  stamp := clock_timestamp();
  select p.id,s.guide_paused into actor,paused
    from studio_private.sessions s join public.studio_players p on p.id=s.player
    where s.token_hash=sha256(uuid_send(p_token)) and p.updated_at>stamp-interval '30 seconds'
      and (p_paused is null or not p.owner);
  if not found then
    raise invalid_authorization_specification using message='Active studio session required';
  end if;
  if p_paused is not null and p_paused<>paused then
    update studio_private.sessions set guide_paused=p_paused where player=actor;
    paused := p_paused;
  end if;

  select bool_or(p.owner),array_agg(p.id) filter (where not p.owner and not s.guide_paused)
    into owner_live,guests
    from public.studio_players p join studio_private.sessions s on s.player=p.id
    where p.updated_at>stamp-interval '30 seconds';
  turn := studio_private.advance_guide(case when not owner_live then guests end,stamp);
  outfit := coalesce((select studio_avatar from public.site_settings where id=1),
    '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}'::jsonb);
  return jsonb_build_object('target',turn.target,'look',outfit,
    'remaining_ms',ceil(extract(epoch from turn.deadline-stamp)*1000)::int,
    'paused',paused,'roaming',not owner_live and guests is null,
    'roam_ms',floor(extract(epoch from stamp)*1000)::bigint);
end $$;

-- Keep the original public.studio_guide entry point, including its grants.
create or replace function studio_private.resolve_guide(p_token uuid) returns jsonb
language sql security invoker set search_path='' as $$
  select studio_private.guide_state(p_token,null)
$$;

create function public.studio_guide_pause(p_token uuid,p_paused boolean) returns jsonb
language sql security invoker set search_path='' as $$
  select studio_private.guide_state(p_token,p_paused)
$$;

-- No side effects on guide reads or preference changes. The client supplies
-- neither the words nor the sender. Normal chat expiry removes the posts.
create function studio_private.guide_say(p_token uuid) returns boolean
language plpgsql security definer set search_path='' as $$
declare
  sender constant uuid := '00000000-0000-4000-8000-000000000001';
  lines constant text[] := array[
    'Take a peek at the project desks. I dusted every pixel.',
    'Got a favorite? Leave it a heart on its desk.',
    'I tried sitting on a bug. Now it’s a feature.',
    'Studio 02 has benches. Even your avatar deserves a break.',
    'My step count is impressive for someone who lives in a browser.',
    'Tap a project to take a closer look. I’ll wait here. Probably.',
    'The big heart in Studio 02 is for the whole portfolio.',
    'I asked the plants for feedback. They said the room is growing on them.'
  ];
  stamp timestamptz;
  paused boolean;
  last_post public.studio_messages;
  line_index int;
begin
  if (nullif(current_setting('request.headers',true),'')::jsonb->>'origin')
      is distinct from 'https://jam-ownstudio.vercel.app' then
    raise insufficient_privilege using message='Production Studio origin required';
  end if;

  -- Serialize against owner joins, opt-outs and simultaneous callers. The
  -- existing sender/time index doubles as a single studio-wide cooldown.
  perform pg_advisory_xact_lock(738915,1);
  stamp := clock_timestamp();
  select s.guide_paused into paused from studio_private.sessions s
    join public.studio_players p on p.id=s.player
    where s.token_hash=sha256(uuid_send(p_token)) and p.updated_at>stamp-interval '30 seconds';
  if not found then
    raise invalid_authorization_specification using message='Active studio session required';
  end if;
  if paused or exists(select from public.studio_players
      where owner and updated_at>stamp-interval '30 seconds') then
    return false;
  end if;
  select * into last_post from public.studio_messages
    where player_id=sender order by created_at desc limit 1;
  if last_post.created_at>stamp-interval '5 minutes' then
    return false;
  end if;
  line_index := 1 + coalesce(array_position(lines,last_post.body),0) % cardinality(lines);
  insert into public.studio_messages(player_id,name,owner,body,created_at,expires_at)
    values(sender,'James’s guide',false,lines[line_index],stamp,stamp+interval '24 hours');
  return true;
end $$;

create function public.studio_guide_say(p_token uuid) returns boolean
language sql security invoker set search_path='' as $$
  select studio_private.guide_say(p_token)
$$;

revoke execute on function studio_private.guide_state, studio_private.guide_say,
  public.studio_guide_pause, public.studio_guide_say from public, anon, authenticated;
grant execute on function studio_private.guide_state, studio_private.guide_say,
  public.studio_guide_pause, public.studio_guide_say to anon, authenticated;

commit;
