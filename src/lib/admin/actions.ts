"use server";

import { refresh, revalidatePath, updateTag } from "next/cache";
import { z } from "zod";
import { portfolioTag } from "@/lib/data";
import { projectSlug } from "@/lib/project-slug";
import { seedSettings } from "@/lib/seed";
import { mediaUrl } from "@/lib/supabase/config";
import { administrator, sessionClient } from "@/lib/supabase/server";
import { avatarSchema } from "./avatar";
import { studioOwnerEntry } from "./studio-owner";
import type { ActionResult } from "./result";
import {
  attachSchema, experienceSchema, groupSchema, loginSchema, portraitLimit, projectSchema, publishSchema, reorderSchema,
  rowSchema, screenSchema, screenshotTypes, settingsSchema, skillSchema, uploadSchema,
} from "./schemas";

type Database = NonNullable<Awaited<ReturnType<typeof administrator>>>;
const bucket = "project-media";
const error = (message: string): ActionResult => ({ ok: false, message });
const saved = (message = "Saved."): ActionResult => ({ ok: true, message });

function invalidate() {
  updateTag(portfolioTag);
  revalidatePath("/");
  revalidatePath("/work/[slug]", "page");
  revalidatePath("/sitemap.xml");
}

async function validated<T>(
  schema: z.ZodType<T>,
  input: unknown,
  write: (db: Database, value: T) => Promise<ActionResult>,
): Promise<ActionResult> {
  const db = await administrator();
  if (!db) return error("Your session expired or you do not have administrator access.");
  const parsed = schema.safeParse(input);
  if (!parsed.success) {
    const { fieldErrors } = z.flattenError(parsed.error);
    return { ok: false, message: "Check the field errors and try again.", fields: fieldErrors };
  }
  return write(db, parsed.data);
}

async function nextOrder(db: Database, table: string, group?: { field: string; id: string }) {
  let query = db.from(table).select("sort_order");
  if (group) query = query.eq(group.field, group.id);
  const { data, error: problem } = await query.order("sort_order", { ascending: false }).limit(1).maybeSingle();
  if (problem) return null;
  return (data?.sort_order ?? -10) + 10;
}

export async function signIn(form: FormData): Promise<ActionResult> {
  const parsed = loginSchema.safeParse(Object.fromEntries(form));
  if (!parsed.success) return { ...error("Enter a valid email and password."), fields: z.flattenError(parsed.error).fieldErrors };
  const db = await sessionClient();
  if (!db) return error("Connect a Supabase project to use the CMS.");
  const { error: problem } = await db.auth.signInWithPassword(parsed.data);
  if (problem || !await administrator()) {
    if (!problem) await db.auth.signOut();
    return error("Sign-in failed. Check your credentials and try again.");
  }
  return { ...saved("Signed in."), redirectTo: "/admin" };
}

export async function signOut(): Promise<ActionResult> {
  const db = await sessionClient();
  if (db) {
    const { error: problem } = await db.auth.signOut({ scope: "local" });
    if (problem) return error("Could not sign out. Try again.");
  }
  return { ...saved("Signed out."), redirectTo: "/admin/login" };
}

export async function saveProject(form: FormData): Promise<ActionResult> {
  const fields = Object.fromEntries(form);
  const input = {
    ...fields,
    slug: !fields.id && typeof fields.name === "string" ? projectSlug(fields.name) : fields.slug,
    highlights: form.getAll("highlights").filter(value => typeof value !== "string" || value.trim()),
  };
  return validated(projectSchema, input, async (db, { id, updated_at, project_link, slug, ...project }) => {
    if (id && !updated_at) return error("Reload the project before saving.");
    const details = z.array(screenSchema.extend({
      previousAlt: z.string(),
      previousCaption: z.string().nullable(),
    })).safeParse(form.getAll("screen_details").map(entry => {
      try { return JSON.parse(String(entry)); } catch { return null; }
    }));
    if (!details.success || (!id && details.data.length)) {
      return error("Check the screenshot details. Alt text is required.");
    }
    // A saved URL also supplies the browser frame's address.
    project.browser_url = project_link ?? project.browser_url;
    const now = new Date().toISOString();
    const order = id ? 0 : await nextOrder(db, "projects");
    if (order === null) return error("Could not determine project order.");
    async function insert(urlSlug: string) {
      return db.from("projects").insert({ ...project, slug: urlSlug, sort_order: order }).select("id").maybeSingle();
    }
    let { data, error: problem } = id
      ? await db.from("projects").update({ ...project, updated_at: now }).eq("id", id).eq("updated_at", updated_at!).select("id").maybeSingle()
      : await insert(slug);
    if (!id && problem?.code === "23505") {
      ({ data, error: problem } = await insert(`${slug.slice(0, 71).replace(/-$/, "")}-${crypto.randomUUID().slice(0, 8)}`));
    }
    if (problem) return error("Could not save the project.");
    if (!data) return error("The project changed in another session. Reload it before saving.");
    const screenshots = await Promise.all(details.data.map(screen => {
      const query = db.from("project_screens").update({ alt: screen.alt, caption: screen.caption })
        .eq("id", screen.id).eq("project_id", data.id).eq("alt", screen.previousAlt);
      return (screen.previousCaption === null ? query.is("caption", null) : query.eq("caption", screen.previousCaption))
        .select("id").maybeSingle();
    }));
    invalidate();
    if (screenshots.some(result => result.error || !result.data)) {
      return error("Project settings saved. Some screenshot details could not be saved. Check the screenshots and try again.");
    }
    if (screenshots.length) return saved("Project and screenshot details saved.");
    if (id) return saved("Project saved.");
    const next = form.get("after_create") === "screenshots" ? "?addScreenshots=1#project-screenshots" : "";
    return { ...saved("Project created."), redirectTo: `/admin/projects/${data.id}${next}` };
  });
}

export async function joinStudioAsOwner(): Promise<ActionResult> {
  return studioOwnerEntry(await administrator());
}

export async function saveStudioAvatar(input: unknown): Promise<ActionResult> {
  return validated(avatarSchema, input, async (db, studio_avatar) => {
    const { data, error: problem } = await db.from("site_settings")
      .update({ studio_avatar, updated_at: new Date().toISOString() }).eq("id", 1).select("id").single();
    if (problem || !data) return error("Could not save the studio avatar. Try again.");
    return saved("Studio avatar saved.");
  });
}

export async function saveSettings(form: FormData): Promise<ActionResult> {
  return validated(settingsSchema, Object.fromEntries(form), async (db, { browser_title, ...settings }) => {
    const values = { id: 1, ...settings, updated_at: new Date().toISOString() };
    const selected = form.get("about_portrait_file");
    const portrait = selected instanceof File && selected.size > 0 ? selected : null;
    if (portrait) {
      return saveSettingsWithPortrait(db, { ...values, browser_title }, { file: portrait });
    }
    let { error: problem } = await db.from("site_settings").upsert({ ...values, browser_title });
    if (problem?.code === "PGRST204" && problem.message.includes("browser_title")) {
      if (browser_title !== seedSettings.browser_title) return error("Apply the browser title database migration before changing this title.");
      ({ error: problem } = await db.from("site_settings").upsert(values));
    }
    if (problem?.code === "PGRST204" && problem.message.includes("about_")) {
      return error("Apply the About content database migration before saving these fields.");
    }
    if (problem) return error("Could not save site content.");
    invalidate();
    return saved("Site content saved.");
  });
}

export async function removeAboutPortrait(src: string): Promise<ActionResult> {
  return validated(z.url({ protocol: /^https?$/ }), src, (db, expected) =>
    saveSettingsWithPortrait(db, { id: 1, updated_at: new Date().toISOString() }, { remove: expected }));
}

async function saveSettingsWithPortrait(
  db: Database,
  values: Partial<z.output<typeof settingsSchema>> & { id: number; updated_at: string },
  change: { file: File } | { remove: string },
): Promise<ActionResult> {
  const file = "file" in change ? change.file : null;
  if (file && file.size > portraitLimit) return error("Choose a portrait image up to 4 MB.");
  if (file && !await imageExtension(file)) return error("Choose a valid PNG, JPEG, or WebP portrait.");

  const settings = db.from("site_settings");
  const current = await settings.select("about_portrait_url").eq("id", values.id).maybeSingle();
  if (current.error) return error("Could not read the current portrait. Try again.");
  const previous: string | null = current.data?.about_portrait_url ?? null;
  if ("remove" in change && change.remove !== previous) {
    return error("The portrait has already changed. Reload the page to see the current photo.");
  }
  const path = file ? `about/${crypto.randomUUID()}.webp` : null;
  const storage = db.storage.from(bucket);
  if (file && path) {
    let image: Buffer;
    try {
      const { default: sharp } = await import("sharp");
      image = await sharp(Buffer.from(await file.arrayBuffer()), { limitInputPixels: 64_000_000 })
        .autoOrient()
        .resize({ width: 1200, height: 1500, fit: "inside", withoutEnlargement: true })
        .webp({ quality: 82 })
        .toBuffer();
    } catch {
      return error("Could not process the portrait. Choose a valid PNG, JPEG, or WebP image.");
    }
    const uploaded = await storage.upload(path, image, { contentType: "image/webp", cacheControl: "3600" });
    if (uploaded.error) return error("Could not upload the portrait. Try again.");
  }

  const next = { ...values, about_portrait_url: path ? mediaUrl(path) : null };
  const query = current.data ? settings.update(next).eq("id", values.id) : settings.upsert(next, { ignoreDuplicates: true });
  const guarded = !current.data ? query : previous === null ? query.is("about_portrait_url", null) : query.eq("about_portrait_url", previous);
  const written = await guarded.select("id").maybeSingle();
  if (written.error || !written.data) {
    // A transport error can hide a committed write. Delete only when we know the upload is unattached.
    if (path && written.status >= 200 && written.status < 500) await discardPortrait(db, path);
    return error(file ? "Could not save the portrait. Refresh to check the current photo." : "Could not remove the portrait. Refresh to check the current photo.");
  }

  invalidate();
  revalidatePath("/admin/content");
  const oldPath = previous?.match(/\/about\/([0-9a-f-]{36}\.(?:png|jpg|webp))$/)?.[1];
  if (oldPath && previous === mediaUrl(`about/${oldPath}`)) await discardPortrait(db, `about/${oldPath}`);
  return saved(file ? "Site content saved and portrait uploaded." : "Portrait removed.");
}

async function discardPortrait(db: Database, path: string) {
  const removed = await db.storage.from(bucket).remove([path]);
  if (removed.error) await db.from("media_cleanup").upsert({ image_path: path });
}

export async function setPublished(form: FormData): Promise<ActionResult> {
  return validated(publishSchema, Object.fromEntries(form), async (db, { id, published }) => {
    const { data, error: problem } = await db.from("projects").update({ published, updated_at: new Date().toISOString() }).eq("id", id).select("id").maybeSingle();
    if (problem || !data) return error("Could not change the project's visibility.");
    invalidate();
    return saved(published ? "Project published." : "Project unpublished.");
  });
}

export async function reorderRow(input: unknown): Promise<ActionResult> {
  return validated(reorderSchema, input, async (db, { collection, id, anchor, after }) => {
    const { error: problem } = await db.rpc("reorder_portfolio_row", {
      collection, target_id: id, anchor_id: anchor, place_after: after,
    });
    const legacyCollection = collection === "projects" || collection === "project_screens";
    if (problem?.code === "PGRST202" || (legacyCollection && problem?.code === "22023")) {
      // Keep existing installations usable while the atomic reorder migration rolls out.
      let query = db.from(collection).select("id").order("sort_order").order("id");
      if (collection === "skills") {
        const { data: skill } = await db.from("skills").select("group_id").eq("id", id).maybeSingle();
        if (!skill) return error("The skill is no longer available.");
        query = query.eq("group_id", skill.group_id);
      } else if (collection === "project_screens") {
        const { data: screenshot } = await db.from("project_screens").select("project_id").eq("id", id).maybeSingle();
        if (!screenshot) return error("The screenshot is no longer available.");
        query = query.eq("project_id", screenshot.project_id);
      }
      const { data: rows, error: readError } = await query;
      if (readError) return error("Could not load the current order.");
      const from = rows.findIndex(row => row.id === id);
      const target = rows.findIndex(row => row.id === anchor);
      if (from < 0 || target < 0) return error("The list changed. Refresh it and try again.");
      const steps = target - from + (after && target < from ? 1 : !after && target > from ? -1 : 0);
      for (let index = 0; index < Math.abs(steps); index++) {
        const { error: moveError } = await db.rpc("move_portfolio_row", { collection, target_id: id, step: Math.sign(steps) });
        if (moveError) {
          invalidate();
          return error("Could not finish moving the row. Check its position and try again.");
        }
      }
    } else if (problem) return error("Could not change the order. Refresh the list and try again.");
    invalidate();
    return saved("Order updated.");
  });
}

async function cleanMedia(db: Database) {
  while (true) {
    const pending = await db.from("media_cleanup").select("image_path").lte("not_before", new Date().toISOString()).order("image_path").limit(100);
    if (pending.error) return false;
    if (!pending.data.length) return true;
    const paths = pending.data.map(row => row.image_path);
    const removed = await db.storage.from(bucket).remove(paths);
    if (removed.error) return false;
    const cleared = await db.from("media_cleanup").delete().in("image_path", paths);
    if (cleared.error) return false;
  }
}

export async function retryMediaCleanup(): Promise<ActionResult> {
  const db = await administrator();
  if (!db) return error("Administrator access is required.");
  const cleaned = await cleanMedia(db);
  refresh();
  return cleaned ? saved("Media cleanup finished.") : error("Storage could not finish cleanup. Try again.");
}

export async function deleteRow(form: FormData): Promise<ActionResult> {
  return validated(rowSchema, Object.fromEntries(form), async (db, { collection, id }) => {
    const { error: problem } = await db.from(collection).delete().eq("id", id);
    if (problem) return error("Could not delete the item.");
    const cleaned = collection === "projects" || collection === "project_screens" ? await cleanMedia(db) : true;
    invalidate();
    return saved(cleaned ? "Deleted." : "Deleted. Storage cleanup is pending and can be retried from Projects.");
  });
}

export async function saveScreen(form: FormData): Promise<ActionResult> {
  return validated(screenSchema, Object.fromEntries(form), async (db, { id, ...screen }) => {
    const { data, error: problem } = await db.from("project_screens").update(screen).eq("id", id).select("id").maybeSingle();
    if (problem || !data) return error("Could not update the screenshot.");
    invalidate();
    return saved("Screenshot details saved.");
  });
}

async function imageExtension(file: Blob) {
  const signature = new Uint8Array(await file.slice(0, 12).arrayBuffer());
  const startsWith = (bytes: number[]) => bytes.every((value, index) => signature[index] === value);
  if (file.type === "image/png" && startsWith([137, 80, 78, 71, 13, 10, 26, 10])) return "png";
  if (file.type === "image/jpeg" && startsWith([255, 216, 255])) return "jpg";
  if (file.type === "image/webp" && startsWith([82, 73, 70, 70]) && String.fromCharCode(...signature.slice(8, 12)) === "WEBP") return "webp";
  return null;
}

export async function requestScreenshotUpload(form: FormData): Promise<ActionResult> {
  return validated(uploadSchema, Object.fromEntries(form), async (db, { project_id, mime }) => {
    const project = await db.from("projects").select("id").eq("id", project_id).maybeSingle();
    if (project.error || !project.data) return error("Save the project before uploading screenshots.");
    const image_path = `projects/${project_id}/${crypto.randomUUID()}.${screenshotTypes[mime]}`;
    const signed = await db.storage.from(bucket).createSignedUploadUrl(image_path);
    if (signed.error) return error("Could not start the upload.");
    const reserved = await db.from("media_cleanup").insert({ image_path, not_before: new Date(Date.now() + 125 * 60_000).toISOString() });
    if (reserved.error) return error("Could not reserve a path for the screenshot.");
    return { ...saved(), upload: { url: signed.data.signedUrl, path: image_path } };
  });
}

export async function attachScreenshot(form: FormData): Promise<ActionResult> {
  return validated(attachSchema, Object.fromEntries(form), async (db, { project_id, path, alt, caption, mime, size }) => {
    if (!path.startsWith(`projects/${project_id}/`) || !path.endsWith(`.${screenshotTypes[mime]}`)) return error("Invalid screenshot path.");
    const file = await db.storage.from(bucket).download(path);
    if (file.error) return error("The screenshot upload did not complete.");
    if (file.data.size !== size || file.data.type !== mime || await imageExtension(file.data) !== screenshotTypes[mime]) {
      return error("The file contents must match PNG, JPEG or WebP.");
    }
    const attached = await db.rpc("attach_project_screen", { target_project: project_id, target_path: path, screen_alt: alt, screen_caption: caption });
    if (attached.error) return error("Could not attach the screenshot to the project.");
    invalidate();
    return saved("Screenshot uploaded.");
  });
}

async function saveProfileRow<T extends { id?: string }>(schema: z.ZodType<T>, form: FormData, table: string) {
  return validated(schema, Object.fromEntries(form), async (db, { id, ...value }) => {
    const group = "group_id" in value && typeof value.group_id === "string"
      ? { field: "group_id", id: value.group_id }
      : undefined;
    const sort_order = id ? 0 : await nextOrder(db, table, group);
    if (sort_order === null) return error("Could not determine item order.");
    const fields: Record<string, unknown> = value;
    const query = id ? db.from(table).update(fields).eq("id", id) : db.from(table).insert({ ...fields, sort_order });
    const { data, error: problem } = await query.select("id").maybeSingle();
    if (problem || !data) return error("Could not save the item.");
    invalidate();
    return saved();
  });
}

export async function saveGroup(form: FormData) { return saveProfileRow(groupSchema, form, "skill_groups"); }
export async function saveSkill(form: FormData) { return saveProfileRow(skillSchema, form, "skills"); }
export async function saveExperience(form: FormData) { return saveProfileRow(experienceSchema, form, "experience"); }
