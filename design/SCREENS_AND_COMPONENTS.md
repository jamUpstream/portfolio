# Screens, components and motion — locked at v3

## Screens (hash routes in mockup; use real routes in build)
1. `/` Home: hero + intro, selected work index, about + skills, experience timeline, contact footer
2. `/work/blip`, `/work/coinfess`, `/work/zest`, `/work/keysmash` — project page: back link, index label, name (display), one-line pitch, meta row (role, stack, platform, year), device-frame stage, overview, highlights, screens gallery, next-project link, footer

Projects: Blip (mobile), Coinfess (mobile, copy TBD), Zest (mobile, copy TBD), KEYSMASH (web, browser frame). Phone projects: 3 phones in stage + 2 in gallery. Web: 1 browser frame in stage + 2 in gallery.

## Components
- Header: fixed, name left, anchor links, pill theme toggle, `mix-blend-mode: difference`
- Label (mono uppercase), Section head (label + h2 on 12-col grid)
- Work row (index, name, tags, year, arrow) inside a list that dims siblings on hover
- Cursor-following preview card (pattern art + name) — desktop pointer only
- Skills column list, Timeline item, Meta row, Highlight list, Next-project link
- Device frames: phone, browser (url pill), window (title) — screen slot takes an `<img>`
- Magnetic pill button, big contact link with underline sweep
- Page-transition curtain (project name shown), custom dot cursor (grows on links)
- Grain overlay (5% noise), theme toggle (follows system, persisted)

## Motion spec
- Easing `cubic-bezier(.2,.7,.1,1)`
- Hero: word-by-word mask slide-up, 70-100ms stagger, 1.1s each
- Scroll reveal: fade + 32px rise, 900ms, IntersectionObserver (threshold .15), rules draw left to right (1.4s)
- Work list: hover row shifts right, siblings drop to .35 opacity, preview follows cursor with 0.12 lerp
- Page transition: curtain rises 650ms, route swap, curtain exits upward 750ms
- Hover: phones/browsers lift 10px; stage pattern scales 1.05
- `prefers-reduced-motion`: disable animations, show content immediately

## Build notes
- Stack decision pending (React + Supabase base; ask Next.js vs Node.js)
- Replace wireframe placeholders with real screenshots (device frames are ready)
- Replace placeholder contact email/links; fill Coinfess and Zest copy
- Mobile (<820px): single column, only first phone shown in stage, cursor and preview disabled
