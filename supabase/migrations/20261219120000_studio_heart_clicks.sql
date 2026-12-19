begin;

-- One temporary nonce per batch of clicks. No player or browser identifier.
create table studio_private.heart_receipts (
  nonce uuid primary key,
  target text not null,
  amount integer not null check (amount between 1 and 50),
  expires_at timestamptz not null default (clock_timestamp() + interval '1 hour')
);
create index studio_heart_expiry on studio_private.heart_receipts(expires_at);
alter table studio_private.heart_receipts enable row level security;
revoke all on studio_private.heart_receipts from public, anon, authenticated;

-- Leave existing totals, browser choices and the old toggle RPC intact so a
-- previously opened tab can only undo the single heart it originally gave.
create function studio_private.add_hearts(p_nonce uuid,p_target text,p_amount integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  counts public.studio_hearts;
begin
  if (nullif(current_setting('request.headers',true),'')::jsonb->>'origin')
      is distinct from 'https://jam-ownstudio.vercel.app' then
    raise insufficient_privilege using message='Production Studio origin required';
  end if;
  if p_nonce is null or p_amount is null or p_amount not between 1 and 50 or
      p_target is null or (p_target<>'portfolio' and not exists (
        select from public.projects p where p.published and p.id::text=p_target
      )) then
    raise invalid_parameter_value using message='Invalid Studio heart batch';
  end if;

  -- Concurrent retries wait for the first receipt to commit with the total.
  insert into studio_private.heart_receipts(nonce,target,amount)
    values(p_nonce,p_target,p_amount) on conflict (nonce) do nothing;
  if found then
    insert into public.studio_hearts as h(target,total,revision) values(p_target,p_amount,p_amount)
      on conflict (target) do update set total=h.total+p_amount,revision=h.revision+p_amount
      returning * into strict counts;
  else
    if not exists(select from studio_private.heart_receipts
        where nonce=p_nonce and target=p_target and amount=p_amount) then
      raise invalid_parameter_value using message='Conflicting Studio heart batch';
    end if;
    select * into strict counts from public.studio_hearts where target=p_target;
  end if;
  return to_jsonb(counts);
end $$;

create function public.studio_add_hearts(p_nonce uuid,p_target text,p_amount integer) returns jsonb
language sql security invoker set search_path='' as $$
  select studio_private.add_hearts(p_nonce,p_target,p_amount)
$$;
revoke execute on function studio_private.add_hearts, public.studio_add_hearts from public, anon, authenticated;
grant execute on function studio_private.add_hearts, public.studio_add_hearts to anon, authenticated;

-- pg_cron is already installed for Studio chat and visits.
select cron.schedule('studio-heart-expiry','* * * * *',
  'delete from studio_private.heart_receipts where expires_at <= statement_timestamp()');

commit;
