begin;

-- Keep the existing RPC, grants, cumulative total and short-lived receipts.
-- The client reuses a browser-specific nonce across reloads and tabs.
create or replace function studio_private.count_visit(p_nonce uuid,p_started_at timestamptz) returns bigint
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

  -- A fresh or expired receipt starts one fixed window. An active receipt
  -- is locked but untouched, so retries cannot slide the expiry forward.
  insert into studio_private.visit_receipts as prior(fingerprint,expires_at)
    values(sha256(uuid_send(p_nonce)),stamp+interval '30 minutes')
    on conflict (fingerprint) do update set expires_at=excluded.expires_at
      where prior.expires_at<=stamp;
  if found then
    update public.studio_totals set total=total+1 where singleton returning total into strict result;
  else
    select total into strict result from public.studio_totals where singleton;
  end if;
  return result;
end $$;

commit;
