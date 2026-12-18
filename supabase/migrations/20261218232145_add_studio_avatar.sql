-- Public read and administrator-only writes use the existing site_settings policies.
alter table public.site_settings add column if not exists studio_avatar jsonb;
