begin;

-- The Studio publishes just one running total. It is independent of the roster.
create table public.studio_totals (
  singleton boolean primary key default true check (singleton),
  total bigint not null default 0 check (total>=0)
);
insert into public.studio_totals default values;
alter table public.studio_totals enable row level security;
revoke all on public.studio_totals from public, anon, authenticated;
grant select on public.studio_totals to anon, authenticated;
create policy "Read the visit total" on public.studio_totals for select to anon, authenticated
  using (true);
alter publication supabase_realtime add table public.studio_totals;

-- Temporary retry protection. No visitor identity, network address or player data.
create table studio_private.visit_receipts (
  fingerprint bytea primary key,
  expires_at timestamptz not null
);
create index studio_visit_expiry on studio_private.visit_receipts(expires_at);
alter table studio_private.visit_receipts enable row level security;
revoke all on studio_private.visit_receipts from public, anon, authenticated;

create function studio_private.count_visit(p_nonce uuid,p_started_at timestamptz) returns bigint
language plpgsql security definer set search_path='' as $$
declare
  stamp timestamptz := clock_timestamp();
  result bigint;
begin
  -- Filter browser previews. Origin is not proof of a human visitor.
  if (nullif(current_setting('request.headers',true),'')::jsonb->>'origin')
      is distinct from 'https://jam-ownstudio.vercel.app' then
    raise insufficient_privilege using message='Production Studio origin required';
  end if;
  if p_nonce is null or p_started_at is null or
      p_started_at not between stamp-interval '10 minutes' and stamp+interval '2 minutes' then
    raise invalid_parameter_value using message='Invalid or expired Studio visit';
  end if;

  -- The unique receipt and increment commit together. Retain the fingerprint
  -- through the whole retry window, including the allowed positive clock skew.
  insert into studio_private.visit_receipts(fingerprint,expires_at)
    values(sha256(uuid_send(p_nonce)),stamp+interval '12 minutes')
    on conflict (fingerprint) do nothing;
  if found then
    update public.studio_totals set total=total+1 where singleton returning total into strict result;
  else
    select total into strict result from public.studio_totals where singleton;
  end if;
  return result;
end $$;

create function public.studio_visit(p_nonce uuid,p_started_at timestamptz) returns bigint
language sql security invoker set search_path='' as $$
  select studio_private.count_visit(p_nonce,p_started_at)
$$;
revoke execute on function studio_private.count_visit, public.studio_visit from public, anon, authenticated;
grant execute on function studio_private.count_visit, public.studio_visit to anon, authenticated;

create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule('studio-visit-expiry','* * * * *',
  'delete from studio_private.visit_receipts where expires_at <= statement_timestamp()');

commit;
