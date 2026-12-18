import { z } from "zod";
import { normalizeProjectLink, studioHref } from "../project-link";

export const id = z.uuid();
export const short = z.string().trim().min(1, "Required").max(200);
const long = z.string().trim().min(1, "Required").max(6000);
const optional = z.string().trim().max(6000).transform(text => text || null);
const webUrl = z.union([z.literal(""), z.url({ protocol: /^https?$/ })]).transform(url => url || null);
const checkbox = z.literal("on").optional().transform(value => value === "on");
export const devices = ["phone", "browser", "window"] as const;
export const arts = ["p1", "p2", "p3", "p4", "p5", "p6"] as const;

export const loginSchema = z.object({ email: z.email(), password: z.string().min(1, "Required").max(1024) });
export const projectSchema = z.object({
  id: id.optional(),
  updated_at: z.iso.datetime({ offset: true }).optional(),
  name: short,
  slug: z.string().trim().min(1, "Required").max(80).regex(/^[a-z0-9]+(?:-[a-z0-9]+)*$/, "Use lowercase letters, numbers and hyphens."),
  tag: short,
  year: short,
  pitch: short,
  role: short,
  stack: short,
  platform: short,
  overview_1: long,
  overview_2: optional,
  highlights: z.array(short).max(24),
  device: z.enum(devices),
  browser_url: optional,
  project_link: z.string().trim().max(2048).optional().transform((value, context) => {
    if (!value) return null;
    const href = normalizeProjectLink(value);
    if (href) return href;
    context.addIssue({ code: "custom", message: "Enter a domain or a valid HTTP or HTTPS link." });
    return z.NEVER;
  }),
  art: z.enum(arts),
  published: checkbox,
});
export const settingsSchema = z.object({
  browser_title: short.optional(),
  studio_url: z.string().trim().max(2048).transform((value, context) => {
    if (!value) return null;
    const href = studioHref(value);
    if (href) return href;
    context.addIssue({ code: "custom", message: "Enter the studio domain or its full HTTPS address." });
    return z.NEVER;
  }).optional(),
  hero_headline: short, hero_intro: long, availability_on: checkbox, availability_text: short, location_text: short,
  about_lead: long, work_heading: short, experience_heading: short, contact_cta: short,
  about_heading: short.optional(), about_background: long.optional(),
  about_portrait_alt: z.union([short, z.literal("")]).optional(),
  email: z.email(), github_url: webUrl, linkedin_url: webUrl, resume_url: webUrl,
});
export const collections = ["projects", "project_screens", "skill_groups", "skills", "experience"] as const;
export const rowSchema = z.object({ collection: z.enum(collections), id });
export const reorderCollections = ["experience", "skill_groups", "skills", "projects", "project_screens"] as const;
export const reorderSchema = z.object({
  collection: z.enum(reorderCollections),
  id, anchor: id, after: z.boolean(),
}).refine(value => value.id !== value.anchor);
export const publishSchema = z.object({ id, published: z.enum(["true", "false"]).transform(value => value === "true") });
export const screenSchema = z.object({ id, alt: short, caption: optional });
export const screenshotTypes = { "image/png": "png", "image/jpeg": "jpg", "image/webp": "webp" } as const;
export const screenshotLimit = 5 * 1024 * 1024;
export const portraitLimit = 4 * 1024 * 1024;
export const uploadSchema = z.object({
  project_id: id, alt: short, caption: optional,
  mime: z.enum(["image/png", "image/jpeg", "image/webp"]),
  size: z.coerce.number().int().min(1).max(screenshotLimit),
});
export const attachSchema = uploadSchema.extend({
  path: z.string().regex(/^projects\/[a-f0-9-]{36}\/[a-f0-9-]{36}\.(png|jpg|webp)$/),
});
export const groupSchema = z.object({ id: id.optional(), title: short });
export const skillSchema = z.object({ id: id.optional(), group_id: id, name: short, tag: optional });
export const experienceSchema = z.object({ id: id.optional(), period: short, title: short, description: long });
