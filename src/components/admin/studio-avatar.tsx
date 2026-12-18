"use client";

import { useContext, useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import { saveStudioAvatar } from "@/lib/admin/actions";
import { DialogContext } from "./dialog";
import styles from "@/app/admin/admin.module.css";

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
