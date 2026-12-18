# James Tercenio · Portfolio

![Folded ivory paper over a charcoal surface](docs/readme/cover.webp)

My personal portfolio for the mobile and web apps I design and build. It includes project case studies, a responsive screenshot gallery, and a CMS for keeping the work and site copy up to date.

**Next.js · TypeScript · CSS · Supabase**

[Preview](#preview) · [Selected work](#selected-work) · [Run locally](#run-locally) · [Enable the CMS](#enable-the-cms)

## Preview

![Dark-mode portfolio homepage with the headline “I turn rough, messy ideas into software.”](docs/readme/home-dark.webp)

| Zest gallery on desktop | Zest gallery on mobile |
| --- | --- |
| <img src="docs/readme/zest-gallery.webp" width="650" alt="Three Zest screens side by side in the desktop portfolio gallery"> | <img src="docs/readme/zest-mobile.webp" width="240" alt="Zest focus timer in the light-mode mobile portfolio gallery"> |

The screenshots are from the running portfolio. The cover is a separate illustration created with ImageGen.

## Selected work

| Project | What it does |
| --- | --- |
| **Blip** | Quick-capture, offline-first notes with tags, search, and reminders. |
| **Coinfess** | A spending journal with searchable entries, optional budgets, and savings goals. |
| **KEYSMASH** | A browser typing test with live speed and accuracy, multiple modes, and personal stats. |
| **Yapper** | A mobile messenger with end-to-end encrypted chats and calls. |
| **Zest** | A focus timer with task planning, adjustable breaks, and weekly reports. |

## Inside the portfolio

- **Public site** — Project case studies, device-framed screenshots, and a full-screen lightbox with keyboard and swipe navigation.
- **Themes** — Saved light and dark modes with curtain transitions and support for reduced motion.
- **CMS** — Publish and reorder projects, manage screenshot captions and alt text, and edit the About section, experience, skills, and contact details. Portrait uploads are saved as WebP.

## Run locally

Use Node.js 22 or newer.

```sh
npm ci
npm run dev
```

Open [localhost:3000](http://localhost:3000). Without a Supabase connection, the public site uses bundled sample content. The previews above show the configured portfolio.

## Enable the CMS

1. Create a Supabase project. Apply the [migrations](supabase/migrations) in filename order, then run the [seed script](supabase/seed.sql) to initialize the site settings and sample content.
2. Enable email and password sign-in, disable public sign-ups, and create the administrator under **Authentication → Users**. Copy the user ID and grant that account access in the SQL editor.

   ```sql
   insert into public.admins (user_id)
   values ('00000000-0000-0000-0000-000000000000');
   ```

   Replace the example UUID with your administrator’s user ID.

3. Copy [`.env.example`](.env.example) to `.env.local` and fill in `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`. For a legacy Supabase project, use its anon key in `NEXT_PUBLIC_SUPABASE_ANON_KEY`. The CMS uses the signed-in account for writes.
4. Restart the development server and sign in at [`/admin`](http://localhost:3000/admin).

The public site lists published projects. Files in the `project-media` bucket are accessible through their direct URLs.

### Connect Portfolio Studio

Deploy [Portfolio Studio](https://github.com/jamUpstream/portfolio-studio) separately. After verifying its public address, open **Admin → Site content → Portfolio Studio**, paste the HTTPS address into **Studio URL**, and save. **Explore in 3D** appears in the public header. Clear the field and save to hide the button. The setting uses the existing site settings permissions.

## Checks and deployment

```sh
npm run lint
npm run typecheck
npm run build
```

For Vercel, select the Next.js preset, configure the same Supabase environment variables, and set `NEXT_PUBLIC_SITE_URL` to your production URL for canonical links and the sitemap.
