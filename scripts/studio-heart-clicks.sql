-- Run as postgres. Exercise real grants and counters, then roll back every edit.
begin;

do $$
declare
  reader text;
  project uuid;
  draft uuid;
begin
  select id into strict project from public.projects where published order by id limit 1;
  select id into draft from public.projects where not published limit 1;
  perform set_config('studio.test_project',project::text,true);
  perform set_config('studio.test_draft',coalesce(draft::text,''),true);
  perform set_config('studio.test_batch',gen_random_uuid()::text,true);
  if exists(select from pg_publication_tables where pubname='supabase_realtime'
    and schemaname='studio_private' and tablename='heart_receipts')
    or not (select relrowsecurity from pg_class where oid='studio_private.heart_receipts'::regclass)
    or not exists(select from cron.job where jobname='studio-heart-expiry' and active) then
    raise exception 'Incorrect receipt visibility or cleanup configuration';
  end if;
  foreach reader in array array['anon','authenticated'] loop
    if has_table_privilege(reader,'studio_private.heart_receipts','SELECT,INSERT,UPDATE,DELETE,TRUNCATE')
      or has_table_privilege(reader,'public.studio_hearts','INSERT,UPDATE,DELETE,TRUNCATE')
      or not has_function_privilege(reader,'public.studio_add_hearts(uuid,text,integer)','EXECUTE') then
      raise exception 'Incorrect heart privileges for %', reader;
    end if;
  end loop;
end $$;

set local role anon;
do $$
declare
  batch uuid := current_setting('studio.test_batch')::uuid;
  project text := current_setting('studio.test_project');
  legacy uuid := gen_random_uuid();
  invalid text;
  amount integer;
  baseline public.studio_hearts;
  expected jsonb;
begin
  foreach invalid in array array['{}','{"origin":"http://localhost:5202"}',
      '{"origin":"https://jam-ownstudio.vercel.app.example.org"}'] loop
    perform set_config('request.headers',invalid,true);
    begin
      perform public.studio_add_hearts(batch,'portfolio',10);
      raise exception 'Non-production origin accepted';
    exception when insufficient_privilege then null; end;
  end loop;
  perform set_config('request.headers','{"origin":"https://jam-ownstudio.vercel.app"}',true);
  foreach invalid in array array[null,'','Portfolio',gen_random_uuid()::text,
      current_setting('studio.test_draft'),project||' '] loop
    begin
      perform public.studio_add_hearts(batch,invalid,10);
      raise exception 'Invalid or unpublished target accepted';
    exception when invalid_parameter_value then null; end;
  end loop;
  foreach amount in array array[null,-1,0,51] loop
    begin
      perform public.studio_add_hearts(batch,'portfolio',amount);
      raise exception 'Invalid amount accepted';
    exception when invalid_parameter_value then null; end;
  end loop;
  begin
    perform public.studio_add_hearts(null,'portfolio',10);
    raise exception 'Missing nonce accepted';
  exception when invalid_parameter_value then null; end;

  select * into strict baseline from public.studio_hearts where target='portfolio';
  expected := jsonb_build_object('target','portfolio','total',baseline.total+10,'revision',baseline.revision+10);
  if public.studio_add_hearts(batch,'portfolio',10) is distinct from expected then
    raise exception 'Ten clicks did not give ten hearts';
  end if;
  begin
    perform public.studio_add_hearts(batch,project,10);
    raise exception 'Batch replayed for another target';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.studio_add_hearts(batch,'portfolio',1);
    raise exception 'Batch replayed with a different amount';
  exception when invalid_parameter_value then null; end;

  -- A delayed retry should return the latest count, even after a legacy undo.
  perform public.studio_set_heart(legacy,'portfolio',true);
  perform public.studio_set_heart(legacy,'portfolio',false);
  expected := jsonb_build_object('target','portfolio','total',baseline.total+10,'revision',baseline.revision+12);
  if public.studio_add_hearts(batch,'portfolio',10) is distinct from expected
      or public.studio_my_hearts(legacy) is distinct from '{}'::text[] then
    raise exception 'Retry changed counts or legacy state';
  end if;
end $$;

set local role authenticated;
do $$
declare
  project text := current_setting('studio.test_project');
  baseline public.studio_hearts;
  expected jsonb;
  previous bigint;
begin
  select total into strict previous from public.studio_hearts where target='portfolio';
  select * into baseline from public.studio_hearts where target=project;
  for i in 1..10 loop
    perform public.studio_add_hearts(gen_random_uuid(),project,1);
  end loop;
  expected := jsonb_build_object('target',project,'total',coalesce(baseline.total,0)+60,
    'revision',coalesce(baseline.revision,0)+60);
  if public.studio_add_hearts(gen_random_uuid(),project,50) is distinct from expected
    or (select total from public.studio_hearts where target='portfolio') is distinct from previous then
    raise exception 'Project clicks failed or affected portfolio';
  end if;
end $$;
reset role;

do $$
begin
  if not exists(select from studio_private.heart_receipts
    where nonce=current_setting('studio.test_batch')::uuid
      and expires_at between now()+interval '59 minutes' and clock_timestamp()+interval '1 hour') then
    raise exception 'Missing or incorrect receipt expiry';
  end if;
end $$;
rollback;
