begin;

create function public.reorder_portfolio_row(collection text, target_id uuid, anchor_id uuid, place_after boolean) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  scope text;
  changed integer;
begin
  if not exists (select 1 from public.admins where user_id = (select auth.uid())) then
    raise exception 'Administrator access required' using errcode = '42501';
  end if;
  if collection is null or collection not in ('experience', 'skill_groups', 'skills', 'projects', 'project_screens')
     or target_id is null or anchor_id is null or target_id = anchor_id or place_after is null then
    raise exception 'Invalid reorder' using errcode = '22023';
  end if;

  scope := case collection
    when 'skills' then 'where group_id = (select group_id from public.skills where id = $1)'
    when 'project_screens' then 'where project_id = (select project_id from public.project_screens where id = $1)'
    else '' end;
  execute format('lock table public.%I in share row exclusive mode', collection);
  execute format(
    'with ranked as (
       select id, row_number() over(order by sort_order, id) as rank from public.%1$I %2$s
     ), anchor as (select rank from ranked where id = $2),
     reordered as (
       select ranked.id, row_number() over(order by case
         when ranked.id = $1 then anchor.rank * 2 + case when $3 then 1 else -1 end
         else ranked.rank * 2 end) as rank
       from ranked cross join anchor
       where exists (select 1 from ranked where id = $1)
     )
     update public.%1$I as item set sort_order = (10 * reordered.rank)::integer
     from reordered where item.id = reordered.id',
    collection, scope
  ) using target_id, anchor_id, place_after;
  get diagnostics changed = row_count;
  if changed = 0 then
    raise exception 'Both rows must be in the same list' using errcode = '22023';
  end if;
end;
$$;

revoke execute on function public.reorder_portfolio_row(text, uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.reorder_portfolio_row(text, uuid, uuid, boolean) to authenticated;

commit;
