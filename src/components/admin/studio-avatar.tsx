"use client";

import { useContext, useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import { joinStudioAsOwner, saveStudioAvatar } from "@/lib/admin/actions";
import { DialogContext } from "./dialog";
import styles from "@/app/admin/admin.module.css";

export function JoinStudio() {
  const [pending, setPending] = useState(false);

  async function join() {
    // Open during the click so the browser allows a new tab and preserves unsaved CMS edits.
    const tab = window.open("about:blank", "_blank");
    if (!tab) {
      toast.error("Allow pop-ups for this site to open the studio.");
      return;
    }
    tab.opener = null;
    tab.document.title = "Joining Portfolio Studio";
    tab.document.body.textContent = "Joining as James…";
    setPending(true);
    try {
      const result = await joinStudioAsOwner();
      if (!result.ok || !result.redirectTo) {
        tab.close();
        toast.error(result.message);
      } else if (!tab.closed) {
        tab.location.replace(result.redirectTo);
      }
    } catch {
      tab.close();
      toast.error("Could not open the studio. Check your connection and try again.");
    } finally {
      setPending(false);
    }
  }

  return <button type="button" className={styles.button} disabled={pending} aria-busy={pending}
    aria-describedby="studio-owner-hint" onClick={join}>{pending ? "Joining…" : "Join as James"}</button>;
}

export function StudioAvatar({ href }: { href: string }) {
  const dialog = useContext(DialogContext);
  const frame = useRef<HTMLIFrameElement>(null);
  const [pending, setPending] = useState(false);
  const url = new URL(href);
  url.searchParams.delete("read");
  url.searchParams.set("owner-editor", "1");
  const origin = url.origin;

  useEffect(() => {
    let saving = false;
    async function receive(event: MessageEvent) {
      const studio = frame.current?.contentWindow;
      if (!studio || event.source !== studio || event.origin !== origin || saving) return;
      if (event.data?.type === "studio-avatar-close") return dialog?.close();
      if (event.data?.type !== "studio-avatar-save") return;
      saving = true;
      setPending(true);
      try {
        const result = await saveStudioAvatar(event.data.look);
        studio.postMessage({ type: "studio-avatar-saved", ok: result.ok }, origin);
        if (!result.ok) toast.error(result.message, { toasterId: dialog?.notificationId });
      } catch {
        studio.postMessage({ type: "studio-avatar-saved", ok: false }, origin);
        toast.error("Could not confirm the save. Check your connection and try again.", { toasterId: dialog?.notificationId });
      } finally {
        saving = false;
        setPending(false);
      }
    }
    window.addEventListener("message", receive);
    return () => window.removeEventListener("message", receive);
  }, [dialog, origin]);

  return <iframe ref={frame} title="Studio avatar editor" className={styles.studioAvatar}
    src={url.href} data-pending={pending} />;
}
