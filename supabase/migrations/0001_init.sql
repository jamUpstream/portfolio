begin;

-- single-row site settings
create table site_settings (
  id int primary key default 1 check (id = 1),
  hero_headline text not null,            -- markup: *word* = muted word. e.g. "I build *small,* *sharp* software."
  hero_intro text not null,
  availability_on boolean not null default true,
  availability_text text not null default 'Open to work',
  location_text text not null default 'Philippines · UTC+8',
  about_lead text not null,
  work_heading text not null default 'Four apps, *fully working.*',
  experience_heading text not null default 'A short path, *a steady direction.*',
  contact_cta text not null default 'Let''s make *something.*',
  email text not null,
  github_url text,
  linkedin_url text,
  resume_url text,
  updated_at timestamptz not null default now()
);

create table projects (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name text not null,
  tag text not null,                      -- "Mobile app", "Web app"
  year text not null,
  pitch text not null,                    -- one-line sub heading
  role text not null,
  stack text not null,
  platform text not null,
  overview_1 text not null,
  overview_2 text,
  highlights text[] not null default '{}',
  device text not null check (device in ('phone','browser','window')),
  browser_url text,                       -- shown in the browser frame url pill
  art text not null default 'p1' check (art in ('p1','p2','p3','p4','p5','p6')),
  sort_order int not null default 0,
  published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table project_screens (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references projects(id) on delete cascade,
  image_path text not null,               -- path in storage bucket project-media
  alt text not null,
  caption text,
  sort_order int not null default 0
);

create table skill_groups (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  sort_order int not null default 0
);
create table skills (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references skill_groups(id) on delete cascade,
  name text not null,
  tag text,
  sort_order int not null default 0
);

create table experience (
  id uuid primary key default gen_random_uuid(),
  period text not null,                   -- "2026 — Now"
  title text not null,
  description text not null,
  sort_order int not null default 0
);

create table public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.admins enable row level security;
revoke all on public.admins from anon, authenticated;
grant select on public.admins to authenticated;
create policy "Administrators can verify their own membership" on public.admins
  for select to authenticated using (user_id = (select auth.uid()));

do $$
declare table_name text;
begin
  foreach table_name in array array['site_settings', 'projects', 'project_screens', 'skill_groups', 'skills', 'experience'] loop
    execute format('alter table public.%I enable row level security', table_name);
    execute format('revoke all on public.%I from anon, authenticated', table_name);
    execute format('grant select on public.%I to anon, authenticated', table_name);
    execute format('grant insert, update, delete on public.%I to authenticated', table_name);
    execute format(
      'create policy "Admins manage content" on public.%I for all to authenticated
       using ((select exists (select 1 from public.admins where user_id = (select auth.uid()))))
       with check ((select exists (select 1 from public.admins where user_id = (select auth.uid()))))',
      table_name
    );
  end loop;
end $$;

create policy "Public settings" on public.site_settings for select to anon, authenticated using (true);
create policy "Public skill groups" on public.skill_groups for select to anon, authenticated using (true);
create policy "Public skills" on public.skills for select to anon, authenticated using (true);
create policy "Public experience" on public.experience for select to anon, authenticated using (true);
create policy "Published projects" on public.projects for select to anon, authenticated using (published);
create policy "Screens of published projects" on public.project_screens for select to anon, authenticated
  using (exists (select 1 from public.projects where id = project_id and published));

create index project_screens_project_order on public.project_screens (project_id, sort_order, id);
create unique index project_screens_image_path on public.project_screens (image_path);
create index skills_group_order on public.skills (group_id, sort_order, id);
create index projects_published_order on public.projects (sort_order, id) where published;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('project-media', 'project-media', true, 5242880, array['image/png', 'image/jpeg', 'image/webp']);

create policy "Admins read project media records" on storage.objects
  for select to authenticated using (
    bucket_id = 'project-media' and
    (select exists (select 1 from public.admins where user_id = (select auth.uid())))
  );
create policy "Admins upload project media" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'project-media' and
    name ~ '^projects/[0-9a-f-]{36}/[0-9a-f-]{36}\.(png|jpg|webp)$' and
    (select exists (select 1 from public.admins where user_id = (select auth.uid())))
  );
create policy "Admins delete project media" on storage.objects
  for delete to authenticated using (
    bucket_id = 'project-media' and
    (select exists (select 1 from public.admins where user_id = (select auth.uid())))
  );

commit;
