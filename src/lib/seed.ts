export const seedSettings = {
  browser_title: "James Tercenio — Product builder",
  studio_url: "",
  hero_headline: "I build *small,* *sharp* software.",
  hero_intro: "I'm James, a product builder. I plan, design and ship mobile and web apps, end to end, from first sketch to the version people actually use.",
  availability_on: true,
  availability_text: "Open to work",
  location_text: "Philippines · UTC+8",
  about_lead: "I like products that do one job well. I plan them, mock them up before writing code, then build them, *usually the same week the idea shows up.*",
  about_heading: "A little about me",
  about_background: "I am an Information Technology graduate from Pangasinan State University with a background in web development, automation, administrative systems, and technical support.",
  about_portrait_url: "",
  about_portrait_alt: "",
  work_heading: "Four apps, *fully working.*",
  experience_heading: "A short path, *a steady direction.*",
  contact_cta: "Let's make *something.*",
  email: "hello@example.com",
  github_url: "",
  linkedin_url: "",
  resume_url: "",
};

export type Project = {
  slug: string;
  name: string;
  tag: string;
  year: string;
  pitch: string;
  role: string;
  stack: string;
  platform: string;
  overview_1: string;
  overview_2: string | null;
  highlights: string[];
  device: "phone" | "browser" | "window";
  browser_url: string | null;
  art: string;
  screens?: { image_path: string; alt: string; caption: string | null }[];
};

const mobile = { tag: "Mobile app", year: "2026", role: "Design & build", stack: "Expo, React Native", platform: "iOS & Android", device: "phone", browser_url: null } as const;
const placeholder = {
  highlights: ["[Key feature one]", "[Key feature two]", "[Key feature three]", "[Key feature four]"],
};

export const seedProjects: Project[] = [
  {
    ...mobile, slug: "blip", name: "Blip", art: "p1",
    pitch: "A quick-capture notes app that opens ready to type, even with no signal.",
    overview_1: "Blip is built around one idea: capturing a thought should take less than a second. It opens straight into a blank note, saves locally first, and syncs whenever it can.",
    overview_2: "Tags, search and reminders sit behind the capture screen instead of in front of it, so the app stays fast when you only want to jot something down.",
    highlights: ["Offline-first storage with instant saves", "Tags and full-text search", "Reminders with local notifications", "Dark mode that follows the system"],
  },
  ...[["coinfess", "Coinfess", "p2"], ["zest", "Zest", "p4"]].map(([slug, name, art]) => ({
    ...mobile, ...placeholder, slug, name, art,
    pitch: `[One-line pitch for ${name} goes here.]`,
    overview_1: `[Overview paragraph one: what ${name} is and the problem it solves.]`,
    overview_2: "[Overview paragraph two: how it works and what makes it different.]",
  })),
  {
    slug: "keysmash", name: "KEYSMASH", tag: "Web app", year: "2026", art: "p5",
    role: "Design & build", stack: "React, TypeScript", platform: "Web", device: "browser", browser_url: "keysmash.app",
    pitch: "A Monkeytype-style typing test with a louder personality.",
    overview_1: "KEYSMASH is a typing speed test in the spirit of Monkeytype, with a neo-brutalist visual style and a focus on instant, distraction-free feedback.",
    overview_2: "The goal was a test that feels responsive on every keystroke, with clean results and a layout that gets out of the way.",
    highlights: ["Timed and word-count modes", "Live speed and accuracy", "Bold, high-contrast interface", "Keyboard-first controls"],
  },
];

export const seedSkillGroups = [
  { title: "Build", skills: [["React / Next.js", "Web"], ["React Native / Expo", "Mobile"], ["TypeScript", "Language"], ["Mockups first", "Design"]] },
  { title: "Backend & data", skills: [["Supabase", "DB & auth"], ["Google Apps Script", "Scripting"], ["APIs & webhooks", "Integration"], ["Airtable", "Data"]] },
  { title: "Automation", skills: [["Zapier / Make.com", "Workflows"], ["n8n", "Workflows"], ["GoHighLevel", "CRM"], ["SOP documentation", "Process"]] },
].map(({ title, skills }) => ({ title, skills: skills.map(([name, tag]) => ({ name, tag })) }));

export const seedExperience = [
  { period: "2026 — Now", title: "Independent product builder", description: "Designing and shipping mobile and web apps, from first sketch to working product." },
  { period: "2024 — 2026", title: "Virtual Assistant & automation specialist", description: "Administrative support and workflow automation for real-estate teams, built on Zapier, GHL and Apps Script." },
  { period: "2020 — 2024", title: "BS Information Technology", description: "Pangasinan State University." },
];
