begin;

-- No extra player, seat, event stream or background job. The next read advances
-- an expired turn. Removing the chosen player also removes the pending turn.
create table studio_private.guide_turn (
  singleton boolean primary key default true check (singleton),
  target uuid not null references public.studio_players(id) on delete cascade,
  deadline timestamptz
);
alter table studio_private.guide_turn enable row level security;
revoke all on studio_private.guide_turn from public, anon, authenticated;

-- Only the locked session resolver below supplies the roster and time.
create function studio_private.advance_guide(guests uuid[], stamp timestamptz)
returns studio_private.guide_turn
language plpgsql security invoker set search_path='' as $$
declare
  turn studio_private.guide_turn;
  previous uuid;
begin
  if coalesce(cardinality(guests),0)=0 then
    delete from studio_private.guide_turn;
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
revoke execute on function studio_private.advance_guide from public, anon, authenticated;

create function studio_private.resolve_guide(p_token uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  stamp timestamptz;
  guests uuid[];
  turn studio_private.guide_turn;
  outfit jsonb;
begin
  -- Share the join/leave lock so two simultaneous readers agree on one choice.
  perform pg_advisory_xact_lock(738915,1);
  stamp := clock_timestamp();
  if not exists (select from studio_private.sessions s
      join public.studio_players p on p.id=s.player
      where s.token_hash=sha256(uuid_send(p_token)) and p.updated_at>stamp-interval '30 seconds') then
    raise invalid_authorization_specification using message='Active studio session required';
  end if;

  select case when not bool_or(p.owner) then array_agg(p.id) end into guests
    from public.studio_players p join studio_private.sessions s on s.player=p.id
    where p.updated_at>stamp-interval '30 seconds';
  turn := studio_private.advance_guide(guests,stamp);
  outfit := coalesce((select studio_avatar from public.site_settings where id=1),
    '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}'::jsonb);
  return jsonb_build_object('target',turn.target,'look',outfit,
    'remaining_ms',ceil(extract(epoch from turn.deadline-stamp)*1000)::int);
end $$;

create function public.studio_guide(p_token uuid) returns jsonb
language sql security invoker set search_path='' as $$
  select studio_private.resolve_guide(p_token)
$$;
revoke execute on function studio_private.resolve_guide, public.studio_guide from public, anon, authenticated;
grant execute on function studio_private.resolve_guide, public.studio_guide to anon, authenticated;

commit;
