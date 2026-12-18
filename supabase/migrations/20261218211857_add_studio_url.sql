-- The existing public-read and admin-write policies on site_settings apply here.
alter table public.site_settings
  add column if not exists studio_url text
  constraint site_settings_studio_url_https check (
    studio_url is null or (studio_url like 'https://_%' and studio_url !~ '[[:space:]]')
  );
