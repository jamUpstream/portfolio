-- REST safe-update mode requires an explicit singleton filter on reset.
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
