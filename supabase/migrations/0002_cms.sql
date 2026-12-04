begin;

create table public.media_cleanup (
  image_path text primary key,
  not_before timestamptz not null default now()
);
alter table public.media_cleanup enable row level security;
revoke all on public.media_cleanup from anon, authenticated;
grant select, insert, update, delete on public.media_cleanup to authenticated;
create policy "Admins manage media cleanup" on public.media_cleanup for all to authenticated
  using ((select exists (select 1 from public.admins where user_id = (select auth.uid()))))
  with check ((select exists (select 1 from public.admins where user_id = (select auth.uid()))));

create schema if not exists private;
create function private.schedule_media_cleanup() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  insert into public.media_cleanup (image_path) values (old.image_path) on conflict do nothing;
  return old;
end;
$$;
create trigger schedule_media_cleanup after delete on public.project_screens
  for each row execute function private.schedule_media_cleanup();

create function public.move_portfolio_row(collection text, target_id uuid, step integer) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  scope text;
begin
  if not exists (select 1 from public.admins where user_id = (select auth.uid())) then
    raise exception 'Administrator access required' using errcode = '42501';
  end if;
  if step is null or step not in (-1, 1) or collection is null or
     collection not in ('projects', 'project_screens', 'skill_groups', 'skills', 'experience') then
    raise exception 'Invalid move' using errcode = '22023';
  end if;
  scope := case collection
    when 'project_screens' then 'where project_id = (select project_id from public.project_screens where id = $1)'
    when 'skills' then 'where group_id = (select group_id from public.skills where id = $1)'
    else ''
  end;

  execute format('lock table public.%I in share row exclusive mode', collection);
  execute format(
    'with ranked as (
       select id, row_number() over(order by sort_order, id) as rank from public.%1$I %2$s
     ), current_rank as (select rank from ranked where id = $1)
     update public.%1$I as item set sort_order = (10 * case
       when ranked.rank = current_rank.rank then ranked.rank + $2
       when ranked.rank = current_rank.rank + $2 then current_rank.rank
       else ranked.rank end)::integer
     from ranked, current_rank where item.id = ranked.id
       and exists (select 1 from ranked as neighbor where neighbor.rank = current_rank.rank + $2)',
    collection, scope
  ) using target_id, step;
end;
$$;
revoke execute on function public.move_portfolio_row(text, uuid, integer) from public, anon, authenticated;
grant execute on function public.move_portfolio_row(text, uuid, integer) to authenticated;

create function public.attach_project_screen(
  target_project uuid, target_path text, screen_alt text, screen_caption text
) returns void
language plpgsql security invoker set search_path = '' as $$
begin
  if not exists (select 1 from public.admins where user_id = (select auth.uid())) then
    raise exception 'Administrator access required' using errcode = '42501';
  end if;
  if target_path not like ('projects/' || target_project || '/%') then
    raise exception 'Invalid screenshot path' using errcode = '22023';
  end if;
  delete from public.media_cleanup where image_path = target_path and not_before > now();
  if not found then
    if exists (select 1 from public.project_screens where image_path = target_path and project_id = target_project) then
      return;
    end if;
    raise exception 'Upload reservation has expired' using errcode = '22023';
  end if;
  insert into public.project_screens (project_id, image_path, alt, caption, sort_order)
    select target_project, target_path, screen_alt, screen_caption, coalesce(max(sort_order), -10) + 10
    from public.project_screens where project_id = target_project;
end;
$$;
revoke execute on function public.attach_project_screen(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.attach_project_screen(uuid, text, text, text) to authenticated;

commit;
