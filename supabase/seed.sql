begin;

insert into public.site_settings (id, hero_headline, hero_intro, availability_on, availability_text, location_text, about_lead, work_heading, experience_heading, contact_cta, email, github_url, linkedin_url, resume_url)
values (1, 'I build *small,* *sharp* software.', 'I''m James, a product builder. I plan, design and ship mobile and web apps, end to end, from first sketch to the version people actually use.', true, 'Open to work', 'Philippines · UTC+8', 'I like products that do one job well. I plan them, mock them up before writing code, then build them, *usually the same week the idea shows up.*', 'Four apps, *fully working.*', 'A short path, *a steady direction.*', 'Let''s make *something.*', 'hello@example.com', null, null, null)
on conflict (id) do nothing;

insert into public.projects (tag, year, role, stack, platform, device, browser_url, slug, name, art, pitch, overview_1, overview_2, highlights, sort_order, published)
values ('Mobile app', '2026', 'Design & build', 'Expo, React Native', 'iOS & Android', 'phone', null, 'blip', 'Blip', 'p1', 'A quick-capture notes app that opens ready to type, even with no signal.', 'Blip is built around one idea: capturing a thought should take less than a second. It opens straight into a blank note, saves locally first, and syncs whenever it can.', 'Tags, search and reminders sit behind the capture screen instead of in front of it, so the app stays fast when you only want to jot something down.', array['Offline-first storage with instant saves', 'Tags and full-text search', 'Reminders with local notifications', 'Dark mode that follows the system'], 0, true)
on conflict (slug) do nothing;

insert into public.projects (tag, year, role, stack, platform, device, browser_url, highlights, slug, name, art, pitch, overview_1, overview_2, sort_order, published)
values ('Mobile app', '2026', 'Design & build', 'Expo, React Native', 'iOS & Android', 'phone', null, array['[Key feature one]', '[Key feature two]', '[Key feature three]', '[Key feature four]'], 'coinfess', 'Coinfess', 'p2', '[One-line pitch for Coinfess goes here.]', '[Overview paragraph one: what Coinfess is and the problem it solves.]', '[Overview paragraph two: how it works and what makes it different.]', 10, true)
on conflict (slug) do nothing;

insert into public.projects (tag, year, role, stack, platform, device, browser_url, highlights, slug, name, art, pitch, overview_1, overview_2, sort_order, published)
values ('Mobile app', '2026', 'Design & build', 'Expo, React Native', 'iOS & Android', 'phone', null, array['[Key feature one]', '[Key feature two]', '[Key feature three]', '[Key feature four]'], 'zest', 'Zest', 'p4', '[One-line pitch for Zest goes here.]', '[Overview paragraph one: what Zest is and the problem it solves.]', '[Overview paragraph two: how it works and what makes it different.]', 20, true)
on conflict (slug) do nothing;

insert into public.projects (slug, name, tag, year, art, role, stack, platform, device, browser_url, pitch, overview_1, overview_2, highlights, sort_order, published)
values ('keysmash', 'KEYSMASH', 'Web app', '2026', 'p5', 'Design & build', 'React, TypeScript', 'Web', 'browser', 'keysmash.app', 'A Monkeytype-style typing test with a louder personality.', 'KEYSMASH is a typing speed test in the spirit of Monkeytype, with a neo-brutalist visual style and a focus on instant, distraction-free feedback.', 'The goal was a test that feels responsive on every keystroke, with clean results and a layout that gets out of the way.', array['Timed and word-count modes', 'Live speed and accuracy', 'Bold, high-contrast interface', 'Keyboard-first controls'], 30, true)
on conflict (slug) do nothing;

insert into public.skill_groups (id, title, sort_order)
values ('10000000-0000-4000-8000-000000000100', 'Build', 0)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000200', '10000000-0000-4000-8000-000000000100', 'React / Next.js', 'Web', 0)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000201', '10000000-0000-4000-8000-000000000100', 'React Native / Expo', 'Mobile', 10)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000202', '10000000-0000-4000-8000-000000000100', 'TypeScript', 'Language', 20)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000203', '10000000-0000-4000-8000-000000000100', 'Mockups first', 'Design', 30)
on conflict (id) do nothing;

insert into public.skill_groups (id, title, sort_order)
values ('10000000-0000-4000-8000-000000000101', 'Backend & data', 10)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000300', '10000000-0000-4000-8000-000000000101', 'Supabase', 'DB & auth', 0)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000301', '10000000-0000-4000-8000-000000000101', 'Google Apps Script', 'Scripting', 10)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000302', '10000000-0000-4000-8000-000000000101', 'APIs & webhooks', 'Integration', 20)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000303', '10000000-0000-4000-8000-000000000101', 'Airtable', 'Data', 30)
on conflict (id) do nothing;

insert into public.skill_groups (id, title, sort_order)
values ('10000000-0000-4000-8000-000000000102', 'Automation', 20)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000400', '10000000-0000-4000-8000-000000000102', 'Zapier / Make.com', 'Workflows', 0)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000401', '10000000-0000-4000-8000-000000000102', 'n8n', 'Workflows', 10)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000402', '10000000-0000-4000-8000-000000000102', 'GoHighLevel', 'CRM', 20)
on conflict (id) do nothing;

insert into public.skills (id, group_id, name, tag, sort_order)
values ('10000000-0000-4000-8000-000000000403', '10000000-0000-4000-8000-000000000102', 'SOP documentation', 'Process', 30)
on conflict (id) do nothing;

insert into public.experience (id, period, title, description, sort_order)
values ('10000000-0000-4000-8000-000000000500', '2026 — Now', 'Independent product builder', 'Designing and shipping mobile and web apps, from first sketch to working product.', 0)
on conflict (id) do nothing;

insert into public.experience (id, period, title, description, sort_order)
values ('10000000-0000-4000-8000-000000000501', '2024 — 2026', 'Virtual Assistant & automation specialist', 'Administrative support and workflow automation for real-estate teams, built on Zapier, GHL and Apps Script.', 10)
on conflict (id) do nothing;

insert into public.experience (id, period, title, description, sort_order)
values ('10000000-0000-4000-8000-000000000502', '2020 — 2024', 'BS Information Technology', 'Pangasinan State University.', 20)
on conflict (id) do nothing;

commit;
