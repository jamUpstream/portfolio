-- Run as postgres after the migration. No writes to CMS data. All hearts roll back.
begin;

do $$
declare
  reader text;
  published_id uuid;
  draft_id uuid;
begin
  select id into strict published_id from public.projects where published order by id limit 1;
  select id into draft_id from public.projects where not published limit 1;
  perform set_config('studio.test_project',published_id::text,true);
  perform set_config('studio.test_draft',coalesce(draft_id::text,''),true);
  perform set_config('studio.test_key',gen_random_uuid()::text,true);
  if not exists(select from pg_publication_tables where pubname='supabase_realtime'
      and schemaname='public' and tablename='studio_hearts')
    or exists(select from pg_publication_tables where pubname='supabase_realtime'
      and schemaname='studio_private' and tablename='heart_keys') then
    raise exception 'Incorrect heart publication';
  end if;
  foreach reader in array array['anon','authenticated'] loop
    if not has_table_privilege(reader,'public.studio_hearts','SELECT')
      or has_table_privilege(reader,'public.studio_hearts','INSERT,UPDATE,DELETE,TRUNCATE')
      or has_table_privilege(reader,'studio_private.heart_keys','SELECT,INSERT,UPDATE,DELETE,TRUNCATE')
      or not has_function_privilege(reader,'public.studio_my_hearts(uuid)','EXECUTE')
      or not has_function_privilege(reader,'public.studio_set_heart(uuid,text,boolean)','EXECUTE') then
      raise exception 'Incorrect heart privileges for %',reader;
    end if;
  end loop;
end $$;

set local role anon;
do $$
declare
  a uuid := current_setting('studio.test_key')::uuid;
  b uuid := gen_random_uuid();
  project text := current_setting('studio.test_project');
  invalid text;
  baseline jsonb;
  first_like jsonb;
  second_like jsonb;
  removed jsonb;
  project_like jsonb;
begin
  begin
    update public.studio_hearts set total=999 where target='portfolio';
    raise exception 'Direct write allowed';
  exception when insufficient_privilege then null; end;
  foreach invalid in array array['{}','{"origin":"http://localhost:5202"}',
      '{"origin":"https://jam-ownstudio.vercel.app.example.org"}'] loop
    perform set_config('request.headers',invalid,true);
    begin
      perform public.studio_set_heart(a,'portfolio',true);
      raise exception 'Non-production origin accepted';
    exception when insufficient_privilege then null; end;
  end loop;
  perform set_config('request.headers','{"origin":"https://jam-ownstudio.vercel.app"}',true);
  foreach invalid in array array[null,'','Portfolio',gen_random_uuid()::text,
      current_setting('studio.test_draft'),project||' ',nullif(upper(project),project)] loop
    begin
      perform public.studio_set_heart(a,invalid,true);
      raise exception 'Invalid or unpublished target accepted';
    exception when invalid_parameter_value then null; end;
  end loop;
  begin
    perform public.studio_set_heart(null,'portfolio',true);
    raise exception 'Null browser key accepted';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.studio_set_heart(a,'portfolio',null);
    raise exception 'Null desired state accepted';
  exception when invalid_parameter_value then null; end;

  baseline := public.studio_set_heart(a,'portfolio',false);
  if public.studio_my_hearts(a) is distinct from '{}'::text[]
    or baseline is distinct from (select to_jsonb(h)||'{"liked":false}'::jsonb
      from public.studio_hearts h where target='portfolio') then
    raise exception 'Invalid initial state';
  end if;
  first_like := public.studio_set_heart(a,'portfolio',true);
  if first_like is distinct from jsonb_build_object('target','portfolio','liked',true,
      'total',(baseline->>'total')::bigint+1,'revision',(baseline->>'revision')::bigint+1)
    or public.studio_set_heart(a,'portfolio',true) is distinct from first_like
    or public.studio_my_hearts(b) is distinct from '{}'::text[] then
    raise exception 'Like, retry or key isolation failed';
  end if;
  second_like := public.studio_set_heart(b,'portfolio',true);
  if second_like is distinct from jsonb_build_object('target','portfolio','liked',true,
      'total',(baseline->>'total')::bigint+2,'revision',(baseline->>'revision')::bigint+2)
    or public.studio_set_heart(a,'portfolio',true) is distinct from second_like then
    raise exception 'Second browser or retry after another like failed';
  end if;
  project_like := public.studio_set_heart(a,project,true);
  if project_like is distinct from (select to_jsonb(h)||'{"liked":true}'::jsonb
      from public.studio_hearts h where target=project)
    or public.studio_set_heart(a,project,true) is distinct from project_like
    or public.studio_my_hearts(b) is distinct from array['portfolio']
    or public.studio_my_hearts(a) is distinct from array[project,'portfolio'] then
    raise exception 'Project heart not independent';
  end if;
  removed := public.studio_set_heart(a,'portfolio',false);
  if removed is distinct from jsonb_build_object('target','portfolio','liked',false,
      'total',(baseline->>'total')::bigint+1,'revision',(baseline->>'revision')::bigint+3)
    or public.studio_set_heart(a,'portfolio',false) is distinct from removed
    or public.studio_my_hearts(a) is distinct from array[project]
    or public.studio_my_hearts(b) is distinct from array['portfolio'] then
    raise exception 'Undo or retry changed unrelated hearts';
  end if;
end $$;

set local role authenticated;
do $$
declare
  a uuid := current_setting('studio.test_key')::uuid;
  project text := current_setting('studio.test_project');
  previous public.studio_hearts;
begin
  select * into strict previous from public.studio_hearts where target=project;
  if public.studio_set_heart(a,project,false) is distinct from jsonb_build_object(
      'target',project,'liked',false,'total',previous.total-1,'revision',previous.revision+1) then
    raise exception 'Authenticated project undo failed';
  end if;
  if public.studio_my_hearts(a) is distinct from '{}'::text[] then
    raise exception 'Browser retained removed hearts';
  end if;
end $$;
rollback;
