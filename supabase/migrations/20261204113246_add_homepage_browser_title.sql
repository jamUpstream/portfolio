alter table public.site_settings
  add column if not exists browser_title text not null default 'James Tercenio — Product builder'
  constraint site_settings_browser_title_length check (char_length(btrim(browser_title)) between 1 and 200);
