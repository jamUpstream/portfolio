create policy "Admins upload About portraits" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'project-media' and
    name ~ '^about/[0-9a-f-]{36}\.(png|jpg|webp)$' and
    (select exists (select 1 from public.admins where user_id = (select auth.uid())))
  );
