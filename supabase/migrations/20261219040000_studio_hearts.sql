begin;

-- The only replicated data is one aggregate per target. Retain zero rows so
-- late Realtime events cannot replace a newer count after the last undo.
create table public.studio_hearts (
  target text primary key,
  total bigint not null default 0 check (total>=0),
  revision bigint not null default 0 check (revision>=total)
);
insert into public.studio_hearts(target) values('portfolio');
alter table public.studio_hearts enable row level security;
revoke all on public.studio_hearts from public, anon, authenticated;
grant select on public.studio_hearts to anon, authenticated;
create policy "Read public heart counts" on public.studio_hearts for select to anon, authenticated
  using (target='portfolio' or exists (
    select from public.projects p where p.published and p.id::text=target
  ));
alter publication supabase_realtime add table public.studio_hearts;

-- One active choice per browser and target. Never store the browser UUID,
-- roster identity or visit data. Undo deletes the private receipt.
create table studio_private.heart_keys (
  fingerprint bytea not null,
  target text not null references public.studio_hearts(target),
  primary key(fingerprint,target)
);
alter table studio_private.heart_keys enable row level security;
revoke all on studio_private.heart_keys from public, anon, authenticated;

create function studio_private.my_hearts(p_key uuid) returns text[]
language sql stable security definer set search_path='' as $$
  select array(
    select h.target from studio_private.heart_keys h
    where h.fingerprint=sha256(uuid_send(p_key))
      and (h.target='portfolio' or exists (
        select from public.projects p where p.published and p.id::text=h.target
      ))
    order by h.target
  )
$$;

create function studio_private.set_heart(p_key uuid,p_target text,p_liked boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  browser bytea := sha256(uuid_send(p_key));
  counts public.studio_hearts;
begin
  -- Filter previews. Origin and browser storage cannot enforce one vote per human.
  if (nullif(current_setting('request.headers',true),'')::jsonb->>'origin')
      is distinct from 'https://jam-ownstudio.vercel.app' then
    raise insufficient_privilege using message='Production Studio origin required';
  end if;
  if p_key is null or p_liked is null or p_target is null or
    (p_target<>'portfolio' and not exists (
      select from public.projects p where p.published and p.id::text=p_target
    )) then
    raise invalid_parameter_value using message='Invalid Studio heart';
  end if;

  -- Serialize edits for this target only, including its first two voters.
  -- A repeated request returns current counts without bumping the revision.
  insert into public.studio_hearts(target) values(p_target) on conflict do nothing;
  select * into strict counts from public.studio_hearts where target=p_target for update;
  if p_liked then
    insert into studio_private.heart_keys(fingerprint,target) values(browser,p_target)
      on conflict do nothing;
  else
    delete from studio_private.heart_keys where fingerprint=browser and target=p_target;
  end if;
  if found then
    update public.studio_hearts
      set total=total+case when p_liked then 1 else -1 end,revision=revision+1
      where target=p_target returning * into strict counts;
  end if;
  return to_jsonb(counts)||jsonb_build_object('liked',p_liked);
end $$;

create function public.studio_my_hearts(p_key uuid) returns text[]
language sql stable security invoker set search_path='' as $$
  select studio_private.my_hearts(p_key)
$$;
create function public.studio_set_heart(p_key uuid,p_target text,p_liked boolean) returns jsonb
language sql security invoker set search_path='' as $$
  select studio_private.set_heart(p_key,p_target,p_liked)
$$;
revoke execute on function studio_private.my_hearts, studio_private.set_heart,
  public.studio_my_hearts, public.studio_set_heart from public, anon, authenticated;
grant execute on function studio_private.my_hearts, studio_private.set_heart,
  public.studio_my_hearts, public.studio_set_heart to anon, authenticated;

commit;
