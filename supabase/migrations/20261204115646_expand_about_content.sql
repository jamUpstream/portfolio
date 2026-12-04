alter table public.site_settings
  add column if not exists about_heading text not null default 'A little about me',
  add column if not exists about_background text not null default 'I am an Information Technology graduate from Pangasinan State University with a background in web development, automation, administrative systems, and technical support.',
  add column if not exists about_portrait_url text,
  add column if not exists about_portrait_alt text;
