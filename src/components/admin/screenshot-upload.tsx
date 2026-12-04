"use client";

import { useContext, useId, useState, type FormEvent } from "react";
import { createPortal } from "react-dom";
import { toast } from "sonner";
import { attachScreenshot, requestScreenshotUpload } from "@/lib/admin/actions";
import { screenshotLimit, screenshotTypes } from "@/lib/admin/schemas";
import styles from "@/app/admin/admin.module.css";
import { DialogContext } from "./dialog";

type SelectedFile = { id: string; file: File; alt: string; caption: string };
const validTypes = Object.keys(screenshotTypes);

export function ScreenshotUpload({ projectId }: { projectId: string }) {
  const dialog = useContext(DialogContext);
  const formId = useId();
  const [queue, setQueue] = useState<SelectedFile[]>([]);
  const [progress, setProgress] = useState<{ total: number; completed: number } | null>(null);
  const [uploadErrors, setUploadErrors] = useState<string[]>([]);

  function select(files: FileList | null) {
    const valid: SelectedFile[] = [];
    const rejected: string[] = [];
    for (const file of Array.from(files ?? [])) {
      if (!validTypes.includes(file.type) || !file.size || file.size > screenshotLimit) rejected.push(file.name);
      else valid.push({ id: crypto.randomUUID(), file, alt: "", caption: "" });
    }
    setQueue(current => [...current, ...valid]);
    if (rejected.length) {
      toast.error("Some screenshots could not be added.", {
        description: `${rejected.join(", ")}. Choose non-empty PNG, JPEG, or WebP files up to 5 MB each.`,
        toasterId: dialog?.notificationId,
      });
    }
  }

  async function upload(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!queue.length || progress) return;
    setProgress({ total: queue.length, completed: 0 });
    setUploadErrors([]);
    const notification = toast.loading("Uploading screenshots…", { toasterId: dialog?.notificationId });
    const errors: string[] = [];
    let success = 0;
    for (const [index, { id, file, alt, caption }] of queue.entries()) {
      const data = new FormData();
      data.set("project_id", projectId);
      data.set("alt", alt);
      data.set("caption", caption);
      data.set("mime", file.type);
      data.set("size", String(file.size));
      try {
        const prepared = await requestScreenshotUpload(data);
        if (!prepared.ok) {
          errors.push(`${file.name} · ${prepared.fields ? Object.values(prepared.fields).flat().join(" ") : prepared.message}`);
        } else if (prepared.upload) {
          const body = new FormData();
          body.set("cacheControl", "3600");
          body.set("", file);
          const uploaded = await fetch(prepared.upload.url, { method: "PUT", body, headers: { "x-upsert": "false" } });
          if (!uploaded.ok) throw new Error("Storage upload failed.");
          data.set("path", prepared.upload.path);
          const result = await attachScreenshot(data);
          if (result.ok) {
            success++;
            setQueue(current => current.filter(item => item.id !== id));
          } else errors.push(`${file.name} · ${result.fields ? Object.values(result.fields).flat().join(" ") : result.message}`);
        } else throw new Error("Missing upload URL.");
      } catch {
        errors.push(`${file.name} · Upload failed. Try again.`);
      }
      setProgress({ total: queue.length, completed: index + 1 });
    }
    if (errors.length) {
      setUploadErrors(errors);
      toast.error(`${success} of ${queue.length} screenshots uploaded.`, {
        id: notification, toasterId: dialog?.notificationId, description: "See the file errors below and retry the failed uploads.",
      });
    } else {
      toast.dismiss(notification);
      dialog?.close();
      toast.success(success === 1 ? "Screenshot uploaded." : `${success} screenshots uploaded.`);
    }
    setProgress(null);
  }

  function change(id: string, field: "alt" | "caption", value: string) {
    setQueue(current => current.map(item => item.id === id ? { ...item, [field]: value } : item));
  }

  const submit = !!queue.length && <button type="submit" form={formId} data-primary="true" className={styles.button}
    disabled={Boolean(progress)}>{progress ? "Uploading…" : "Upload screenshots"}</button>;
  return <form id={formId} className={styles.upload} onSubmit={upload} data-pending={Boolean(progress)}>
    <label className={styles.field}><span>Add screenshots</span>
      <input type="file" accept={validTypes.join(",")} multiple disabled={Boolean(progress)} onChange={event => {
        select(event.target.files);
        event.target.value = "";
      }} />
      <small>PNG, JPEG, or WebP. Up to 5 MB per file.</small>
    </label>
    <div className={styles.uploads}>
      {queue.map(({ id, file, alt, caption }) => <div key={id}>
        <strong>{file.name}</strong>
        <label className={styles.field}><span>Alt text</span><input value={alt} disabled={Boolean(progress)} onChange={event => change(id, "alt", event.target.value)} required maxLength={200} /></label>
        <label className={styles.field}><span>Caption</span><input value={caption} disabled={Boolean(progress)} onChange={event => change(id, "caption", event.target.value)} maxLength={200} /></label>
        <button type="button" className={styles.button} disabled={Boolean(progress)} onClick={() => setQueue(current => current.filter(item => item.id !== id))}>Remove</button>
      </div>)}
    </div>
    {dialog?.actions ? createPortal(submit, dialog.actions) : submit}
    {progress && <label>Uploading {progress.completed} of {progress.total} <progress value={progress.completed} max={progress.total} /></label>}
    {!!uploadErrors.length && <ul className={styles.errors} aria-label="Screenshot upload errors">
      {uploadErrors.map((message, index) => <li key={index}>{message}</li>)}
    </ul>}
  </form>;
}
