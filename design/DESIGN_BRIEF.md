# DESIGN BRIEF — James Tercenio · Product builder portfolio

Status: **LOCKED — mockup v3** (approved 2026-11-30). Changes after this reopen the design loop and bump the version.

## Identity
- Name/title: James Tercenio — Product builder
- Platform: web (responsive), single-page home + full project pages
- Stack decision for build: React + Supabase base; Next.js vs Node.js to be asked at build time

## Decisions log
- Direction: quiet editorial (whitespace, serif display, thin rules, mono labels)
- Palette: pure monochrome, no accent. Light + dark with toggle (follows system by default)
- Motion: page transitions (curtain wipe), scroll reveals, hover interactions (cursor preview, magnetic button, row slide)
- Sections: hero+intro, selected work, about+skills, experience timeline, contact footer
- Projects open as full pages with animated transition

## Tokens
- Light: bg #F3F0E9 · ink #121211 · muted #6F6C64 · line #D9D5CA
- Dark:  bg #0F0F0E · ink #EFEBE2 · muted #8E8A80 · line #262523
- Type: Schibsted Grotesk 600 (display, no italics; emphasis via muted tone), Instrument Sans (body), DM Mono (labels)
- Scale (5 steps, fluid): label .75rem · body 1.0625rem · lead clamp(1.25-1.625rem) · h3 clamp(1.75-2.5rem) · h2 clamp(2.5-4.5rem) · display clamp(3-7.25rem); display leading .95-.98, tracking -.045em; display scale max 6.5rem
- Spacing (8px base): 8 / 16 / 24 / 32 / 48 / 64 / 96 / 144; section padding clamp(96-144px); 12-col grid, 24px gutter
- Radius: 0 (cards/rows), 999px (pills, theme toggle)
- Easing: cubic-bezier(.2,.7,.1,1); reveals 900ms; curtain 650ms

## Screens
1. Home (hero, work index, about, experience, contact)
2. Project page x6 (meta grid, visual, overview, highlights, next project)

## Sample content
Projects (full working only): Blip, Coinfess, Zest, KEYSMASH. Coinfess and Zest copy is placeholder until provided.
Experience: BSIT Pangasinan State Univ. 2020–24; VA / automation specialist 2024–26; independent builder 2026–now.

## Open items for build
- Real screenshots to drop into device frames (v2 uses wireframe placeholders)
- Real contact email and links
- Motion intensity (v1 = moderate)

## Changelog
- v1: first full clickable pass
- v2: hero rebuilt on type/spacing scale (headline 2 lines, intro as lead text); tokens for type + spacing applied site-wide; project pages show device frames (phone/browser/window) with wireframe placeholders for screenshots
- v3: display font changed to a heavier grotesk (Schibsted Grotesk), italics removed; projects cut to Blip, Coinfess, Zest, KEYSMASH (Coinfess/Zest placeholder copy)

## Handoff pack
- Final mockup: mockups/v3/index.html
- Tokens: tokens.css
- Screens, components and motion spec: SCREENS_AND_COMPONENTS.md
