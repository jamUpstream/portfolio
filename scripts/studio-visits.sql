-- Run as postgres. Roll back every simulated page and change to the total.
begin;

do $$
declare
  initial_total bigint;
  reader text;
begin
  select total into strict initial_total from public.studio_totals where singleton for update;
  perform set_config('studio.test_total',initial_total::text,true);
  perform set_config('studio.test_nonce',gen_random_uuid()::text,true);
  if not exists(select from pg_publication_tables where pubname='supabase_realtime'
      and schemaname='public' and tablename='studio_totals') then
    raise exception 'Missing total publication';
  end if;
  foreach reader in array array['anon','authenticated'] loop
    if not has_table_privilege(reader,'public.studio_totals','SELECT')
       or has_table_privilege(reader,'public.studio_totals','INSERT,UPDATE,DELETE,TRUNCATE')
       or has_table_privilege(reader,'studio_private.visit_receipts','SELECT,INSERT,UPDATE,DELETE,TRUNCATE')
       or not has_function_privilege(reader,'public.studio_visit(uuid,timestamptz)','EXECUTE') then
      raise exception 'Incorrect counter privileges for %',reader;
    end if;
  end loop;
end $$;

set local role anon;
do $$
declare
  nonce uuid := current_setting('studio.test_nonce')::uuid;
  baseline bigint := current_setting('studio.test_total')::bigint;
  stamp timestamptz := clock_timestamp();
  invalid_stamp timestamptz;
  headers text;
begin
  begin
    update public.studio_totals set total=123456 where singleton;
    raise exception 'Direct update allowed';
  exception when insufficient_privilege then null; end;
  foreach headers in array array['{}','{"origin":"http://localhost:5202"}',
      '{"origin":"https://jam-ownstudio.vercel.app.example.org"}'] loop
    perform set_config('request.headers',headers,true);
    begin
      perform public.studio_visit(nonce,stamp);
      raise exception 'Non-production origin accepted';
    exception when insufficient_privilege then null; end;
  end loop;
  perform set_config('request.headers','{"origin":"https://jam-ownstudio.vercel.app"}',true);
  foreach invalid_stamp in array array[stamp-interval '11 minutes',stamp+interval '3 minutes',null] loop
    begin
      perform public.studio_visit(nonce,invalid_stamp);
      raise exception 'Invalid visit time accepted';
    exception when invalid_parameter_value then null; end;
  end loop;
  begin
    perform public.studio_visit(null,stamp);
    raise exception 'Missing nonce accepted';
  exception when invalid_parameter_value then null; end;
  if (select total from public.studio_totals where singleton) is distinct from baseline then
    raise exception 'Rejected input changed total or counter not visible';
  end if;
  if public.studio_visit(nonce,stamp) is distinct from baseline+1 then
    raise exception 'First visit did not add exactly one';
  end if;
  if public.studio_visit(nonce,stamp) is distinct from baseline+1 then
    raise exception 'Identical retry changed total';
  end if;
  if public.studio_visit(gen_random_uuid(),stamp) is distinct from baseline+2 then
    raise exception 'Another page load at the same instant failed';
  end if;
end $$;

set local role authenticated;
do $$
declare
  nonce uuid := current_setting('studio.test_nonce')::uuid;
  expected bigint := current_setting('studio.test_total')::bigint+2;
begin
  if public.studio_visit(nonce,clock_timestamp()) is distinct from expected
     or (select total from public.studio_totals where singleton) is distinct from expected then
    raise exception 'Retry after another visitor must return the current total';
  end if;
end $$;

reset role;
do $$
declare
  expired bytea := sha256(uuid_send(gen_random_uuid()));
  active_receipt bytea := sha256(uuid_send(current_setting('studio.test_nonce')::uuid));
  cleanup text;
begin
  insert into studio_private.visit_receipts(fingerprint,expires_at)
    values(expired,clock_timestamp()-interval '1 minute');
  select command into cleanup from cron.job where jobname='studio-visit-expiry'
    and schedule='* * * * *' and active and username=current_user;
  if cleanup is distinct from 'delete from studio_private.visit_receipts where expires_at <= statement_timestamp()' then
    raise exception 'Missing or unexpected visit expiry job';
  end if;
  execute cleanup;
  if exists(select from studio_private.visit_receipts where fingerprint=expired)
    or not exists(select from studio_private.visit_receipts where fingerprint=active_receipt)
    or (select total from public.studio_totals where singleton)
        is distinct from current_setting('studio.test_total')::bigint+2 then
    raise exception 'Receipt cleanup failed or modified total';
  end if;
end $$;
rollback;
