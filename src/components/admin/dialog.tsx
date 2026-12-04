"use client";

import { createContext, useContext, useEffect, useId, useRef, useState, type ReactNode } from "react";
import { Toaster } from "sonner";
import styles from "@/app/admin/admin.module.css";

export const DialogContext = createContext<{
  actions: HTMLDivElement | null;
  notificationId: string;
  parentNotificationId?: string;
  destructive: boolean;
  close: () => void;
} | null>(null);

export function AdminDialog({
  label, title = label, wide = false, primary = false, destructive = false, triggerContent = label, confirm, initialOpen = false, children,
}: {
  label: string; title?: string; wide?: boolean; primary?: boolean;
  destructive?: boolean; triggerContent?: ReactNode; confirm?: { label: string; run: () => void };
  initialOpen?: boolean; children: ReactNode;
}) {
  const id = useId();
  const parentDialog = useContext(DialogContext);
  const dialog = useRef<HTMLDialogElement>(null);
  const dirty = useRef(false);
  const backdropPressed = useRef(false);
  const [open, setOpen] = useState(initialOpen);
  const [actions, setActions] = useState<HTMLDivElement | null>(null);
  useEffect(() => {
    if (open) dialog.current?.showModal();
  }, [open]);

  function close() {
    dirty.current = false;
    dialog.current?.close();
    setOpen(false);
  }

  function cancel() {
    if (dialog.current?.querySelector('[data-pending="true"]')) return;
    if (dirty.current && !window.confirm("Discard your unsaved changes?")) return;
    close();
  }

  return <>
    <button type="button" className={styles.button} data-primary={primary} aria-haspopup="dialog" aria-label={label}
      onClick={() => setOpen(true)}>{triggerContent}</button>
    <dialog ref={dialog} className={styles.dialog} data-wide={wide} aria-labelledby={id}
      role={destructive ? "alertdialog" : undefined} aria-describedby={destructive ? `${id}-body` : undefined}
      onPointerDown={event => {
        const bounds = event.currentTarget.getBoundingClientRect();
        backdropPressed.current = event.target === event.currentTarget &&
          (event.clientX < bounds.left || event.clientX > bounds.right || event.clientY < bounds.top || event.clientY > bounds.bottom);
      }}
      onClick={event => {
        if (event.target === event.currentTarget && backdropPressed.current) cancel();
        backdropPressed.current = false;
      }}
      onInputCapture={event => {
        if ((event.target as HTMLElement).closest("dialog") === event.currentTarget) dirty.current = true;
      }}
      onCancel={event => {
        if (event.target !== event.currentTarget) return;
        event.preventDefault();
        cancel();
      }}>
      <div className={styles.dialogHeader}>
        <h2 id={id}>{title}</h2>
      </div>
      {open && <DialogContext.Provider value={{ actions, notificationId: id, parentNotificationId: parentDialog?.notificationId, destructive, close }}>
        <div id={`${id}-body`} className={styles.dialogBody}>{children}</div>
        <Toaster id={id} closeButton containerAriaLabel="Form notifications" className={styles.dialogToasts} />
      </DialogContext.Provider>}
      <footer className={styles.dialogFooter}>
        <div ref={setActions} className={`${styles.actions} ${styles.dialogActions}`}>
          <button type="button" className={styles.button} onClick={cancel}>Cancel</button>
          {confirm && <button type="button" className={styles.button} data-primary="true" data-destructive={destructive}
            onClick={() => { close(); confirm.run(); }}>{confirm.label}</button>}
        </div>
      </footer>
    </dialog>
  </>;
}
