-- Run as postgres. Tests only sentinels created inside this transaction.
begin;

do $$
declare
  baseline bigint;
  reader text;
begin
  select total into strict baseline from public.studio_totals where singleton for update;
  perform set_config('studio.test_total',baseline::text,true);
  perform set_config('studio.test_nonce',gen_random_uuid()::text,true);
  perform set_config('studio.test_before',clock_timestamp()::text,true);
  foreach reader in array array['anon','authenticated'] loop
    if not has_table_privilege(reader,'public.studio_totals','SELECT')
      or has_table_privilege(reader,'public.studio_totals','INSERT,UPDATE,DELETE,TRUNCATE')
      or has_table_privilege(reader,'studio_private.visit_receipts','SELECT,INSERT,UPDATE,DELETE,TRUNCATE')
      or not has_function_privilege(reader,'public.studio_visit(uuid,timestamptz)','EXECUTE') then
      raise exception 'Incorrect visit privileges for %',reader;
    end if;
  end loop;
end $$;

set local role anon;
do $$
declare
  nonce uuid := current_setting('studio.test_nonce')::uuid;
  baseline bigint := current_setting('studio.test_total')::bigint;
  stamp timestamptz := clock_timestamp();
  bad_time timestamptz;
begin
  perform set_config('request.headers','{"origin":"http://localhost:4188"}',true);
  begin
    perform public.studio_visit(nonce,stamp);
    raise exception 'Preview accepted';
  exception when insufficient_privilege then null; end;
  perform set_config('request.headers','{"origin":"https://jam-ownstudio.vercel.app"}',true);
  foreach bad_time in array array[stamp-interval '11 minutes',stamp+interval '3 minutes',null] loop
    begin
      perform public.studio_visit(nonce,bad_time);
      raise exception 'Invalid timestamp accepted';
    exception when invalid_parameter_value then null; end;
  end loop;
  begin
    perform public.studio_visit(null,stamp);
    raise exception 'Missing nonce accepted';
  exception when invalid_parameter_value then null; end;
  if public.studio_visit(nonce,stamp) is distinct from baseline+1 then
    raise exception 'First visit did not count once';
  end if;
  if public.studio_visit(nonce,stamp) is distinct from baseline+1 then
    raise exception 'Retry counted twice';
  end if;
  if public.studio_visit(gen_random_uuid(),stamp) is distinct from baseline+2 then
    raise exception 'Another browser was suppressed';
  end if;
end $$;

reset role;
do $$
declare
  key bytea := sha256(uuid_send(current_setting('studio.test_nonce')::uuid));
  expiry timestamptz;
begin
  select expires_at into strict expiry from studio_private.visit_receipts where fingerprint=key;
  if expiry not between current_setting('studio.test_before')::timestamptz+interval '30 minutes'
                    and clock_timestamp()+interval '30 minutes' then
    raise exception 'Expected a fixed 30-minute cooldown based on server time';
  end if;
  -- Model an active window with a minute left. Reloading must not extend it.
  update studio_private.visit_receipts set expires_at=clock_timestamp()+interval '1 minute'
    where fingerprint=key returning expires_at into strict expiry;
  perform set_config('studio.test_expiry',expiry::text,true);
end $$;

set local role authenticated;
do $$
begin
  if public.studio_visit(current_setting('studio.test_nonce')::uuid,clock_timestamp())
      is distinct from current_setting('studio.test_total')::bigint+2 then
    raise exception 'Reload during cooldown failed to return the unchanged current total';
  end if;
end $$;

reset role;
do $$
declare
  key bytea := sha256(uuid_send(current_setting('studio.test_nonce')::uuid));
begin
  if (select expires_at from studio_private.visit_receipts where fingerprint=key)
      is distinct from current_setting('studio.test_expiry')::timestamptz then
    raise exception 'Reload moved the window';
  end if;
  -- Leave an expired receipt in place, as happens between cleanup ticks.
  update studio_private.visit_receipts set expires_at=clock_timestamp()-interval '1 second'
    where fingerprint=key;
end $$;

set local role anon;
do $$
declare
  nonce uuid := current_setting('studio.test_nonce')::uuid;
  expected bigint := current_setting('studio.test_total')::bigint+3;
begin
  if public.studio_visit(nonce,clock_timestamp()) is distinct from expected then
    raise exception 'Expired receipt suppressed returning visit';
  end if;
  if public.studio_visit(nonce,clock_timestamp()) is distinct from expected
    or (select total from public.studio_totals where singleton) is distinct from expected then
    raise exception 'Returning visit failed to start a new cooldown';
  end if;
end $$;
rollback;
