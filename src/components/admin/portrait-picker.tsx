"use client";

import Image from "next/image";
import { useEffect, useId, useState, useTransition } from "react";
import { toast } from "sonner";
import { removeAboutPortrait } from "@/lib/admin/actions";
import { portraitLimit, screenshotTypes } from "@/lib/admin/schemas";
import styles from "@/app/admin/admin.module.css";
import { AdminDialog } from "./dialog";

const formats = Object.keys(screenshotTypes);

export function PortraitPicker({ src, alt }: { src?: string | null; alt?: string | null }) {
  const id = useId();
  const [preview, setPreview] = useState<string>();
  const [removing, startRemoval] = useTransition();
  useEffect(() => {
    if (preview) return () => URL.revokeObjectURL(preview);
  }, [preview]);

  function remove() {
    if (!src || removing) return;
    startRemoval(async () => {
      try {
        const result = await removeAboutPortrait(src);
        if (result.ok) toast.success(result.message);
        else toast.error(result.message);
      } catch {
        toast.error("Could not confirm portrait removal. Refresh the page and check the current photo.");
      }
    });
  }

  const image = preview || src;
  return <div className={styles.field}>
    <label htmlFor={id}>Portrait image</label>
    {image && <div className={styles.actions}>
      <Image src={image} alt={preview ? "New portrait preview" : alt || "Current portrait"}
        className={styles.portraitPreview} width={96} height={120} unoptimized referrerPolicy="no-referrer" />
      {src && (removing
        ? <button type="button" className={styles.button} disabled>Removing…</button>
        : <AdminDialog label="Remove portrait" destructive confirm={{ label: "Remove portrait", run: remove }}>
          <p>The portrait will be removed from the public About section.</p>
        </AdminDialog>)}
    </div>}
    <input id={id} type="file" name="about_portrait_file" accept={formats.join(",")} aria-describedby={`${id}-hint`} disabled={removing}
      onChange={event => {
        const input = event.currentTarget;
        const file = input.files?.[0];
        const invalid = file && (!formats.includes(file.type) || !file.size || file.size > portraitLimit);
        input.setCustomValidity(invalid ? "Choose a non-empty PNG, JPEG, or WebP image up to 4 MB." : "");
        setPreview(file && !invalid ? URL.createObjectURL(file) : undefined);
        if (invalid) input.reportValidity();
      }} />
    <small id={`${id}-hint`}>PNG, JPEG, or WebP up to 4 MB. Saves as WebP.</small>
  </div>;
}
