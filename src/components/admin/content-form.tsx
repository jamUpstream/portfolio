"use client";

import { unstable_isUnrecognizedActionError } from "next/navigation";
import type { ReactNode } from "react";
import { saveSettings } from "@/lib/admin/actions";
import { portraitLimit } from "@/lib/admin/schemas";
import { ActionForm } from "./form";

// Leave room for the text fields and multipart overhead under a 1 MB request limit.
const portraitRequestLimit = 768 * 1024;

async function preparePortrait(file: File) {
  const bitmap = await createImageBitmap(file);
  try {
    const canvas = document.createElement("canvas");
    const context = canvas.getContext("2d");
    if (!context) throw new Error("Image processing is unavailable.");
    const scale = Math.min(1, 1200 / bitmap.width, 1500 / bitmap.height);
    for (const factor of [1, 0.75, 0.5, 0.3]) {
      canvas.width = Math.max(1, Math.round(bitmap.width * scale * factor));
      canvas.height = Math.max(1, Math.round(bitmap.height * scale * factor));
      context.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
      const blob = await new Promise<Blob | null>(resolve => canvas.toBlob(resolve, "image/webp", 0.9));
      if (blob?.size && blob.size <= portraitRequestLimit) {
        return new File([blob], blob.type === "image/webp" ? "portrait.webp" : "portrait.png", { type: blob.type });
      }
    }
    throw new Error("Image could not be resized for upload.");
  } finally {
    bitmap.close();
  }
}

async function saveContent(form: FormData) {
  const portrait = form.get("about_portrait_file");
  if (portrait instanceof File && portrait.size > portraitLimit) {
    return { ok: false, message: "Choose a portrait image up to 4 MB." };
  }
  if (portrait instanceof File && portrait.size > portraitRequestLimit) {
    try {
      form.set("about_portrait_file", await preparePortrait(portrait));
    } catch {
      return { ok: false, message: "Could not prepare the portrait. Choose a smaller PNG, JPEG, or WebP image and try again." };
    }
  }
  try {
    return await saveSettings(form);
  } catch (error) {
    if (unstable_isUnrecognizedActionError(error)) {
      return { ok: false, message: "This editor is out of date. Copy any unsaved text, then reload the page." };
    }
    return { ok: false, message: "The server did not confirm the save. Check your connection and try again." };
  }
}

export function ContentForm({ children }: { children: ReactNode }) {
  return <ActionForm heading="Site content" action={saveContent} submit="Save site content" warn>{children}</ActionForm>;
}
