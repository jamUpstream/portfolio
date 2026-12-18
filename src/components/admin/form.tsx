"use client";

import { useRouter } from "next/navigation";
import { useContext, useEffect, useId, useRef, useState, useTransition, type FormEvent, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { toast } from "sonner";
import { renderMarkup } from "@/lib/markup";
import type { ActionResult, FormAction } from "@/lib/admin/result";
import styles from "@/app/admin/admin.module.css";
import { DialogContext } from "./dialog";

const fieldLabels: Record<string, string> = {
  browser_title: "Browser tab title",
  studio_url: "Studio URL",
  id: "Record", overview_1: "First overview paragraph", overview_2: "Second overview paragraph",
  availability_on: "Open to work", github_url: "GitHub URL", linkedin_url: "LinkedIn URL", resume_url: "Résumé URL",
  project_id: "Project", browser_url: "Browser address or window title", project_link: "Project link",
};

export function ActionForm({ action, children, heading, submit, submitTo, alternateSubmit, compact = false, warn = false, inlineError = false }: {
  action: FormAction;
  children?: ReactNode;
  heading?: string;
  submit: string;
  submitTo?: HTMLElement | null;
  alternateSubmit?: { label: string; name: string; value: string };
  compact?: boolean;
  warn?: boolean;
  inlineError?: boolean;
}) {
  const router = useRouter();
  const dialog = useContext(DialogContext);
  const formId = useId();
  const [pending, startTransition] = useTransition();
  const [fieldErrors, setFieldErrors] = useState<ActionResult["fields"]>();
  const [submitError, setSubmitError] = useState<string>();
  const dirty = useRef(false);

  useEffect(() => {
    if (!warn) return;
    function beforeUnload(event: BeforeUnloadEvent) {
      if (!dirty.current) return;
      event.preventDefault();
      event.returnValue = "";
    }
    function beforeLink(event: MouseEvent) {
      const link = (event.target as Element).closest("a[href]");
      if (!dirty.current || !link || (link as HTMLAnchorElement).target === "_blank" ||
        event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
      if (!window.confirm("Leave this page with unsaved changes?")) {
        event.preventDefault();
        event.stopPropagation();
      }
    }
    window.addEventListener("beforeunload", beforeUnload);
    document.addEventListener("click", beforeLink, true);
    return () => {
      window.removeEventListener("beforeunload", beforeUnload);
      document.removeEventListener("click", beforeLink, true);
    };
  }, [warn]);

  function submitForm(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending) return;
    const data = new FormData(event.currentTarget, (event.nativeEvent as SubmitEvent).submitter);
    setFieldErrors(undefined);
    setSubmitError(undefined);
    function showError(message: string) {
      if (inlineError) setSubmitError(message);
      else toast.error(message, { toasterId: dialog?.notificationId });
    }
    startTransition(async () => {
      try {
        const outcome = await action(data);
        if (outcome.ok) {
          dirty.current = false;
          dialog?.close();
          toast.success(outcome.message, { toasterId: dialog?.parentNotificationId });
          if (outcome.redirectTo) router.push(outcome.redirectTo);
        } else {
          setFieldErrors(outcome.fields);
          showError(outcome.message);
        }
      } catch {
        showError("The request failed. Try again.");
      }
    });
  }
  const actions = dialog?.actions ?? submitTo;
  const buttons = <>
    <button type="submit" form={formId} className={styles.button} data-primary={Boolean(heading || dialog || actions)}
      data-destructive={dialog?.destructive} disabled={pending}>{pending ? "Working…" : submit}</button>
    {alternateSubmit && <button type="submit" form={formId} className={styles.button}
      name={alternateSubmit.name} value={alternateSubmit.value} disabled={pending}>{alternateSubmit.label}</button>}
  </>;
  return <form id={formId} className={compact ? styles.compact : styles.form} data-pending={pending} onSubmit={submitForm} onInput={() => { dirty.current = true; }}>
    {heading && <div className={styles.title}><h1>{heading}</h1>{buttons}</div>}
    {children}
    {submitError && <p className={styles.formError} role="alert">{submitError}</p>}
    {!heading && (actions ? createPortal(buttons, actions) : buttons)}
    {fieldErrors && <div className={styles.message}>
      <ul className={styles.errors} aria-label="Field errors">
        {Object.entries(fieldErrors).flatMap(([field, errors]) => errors?.map(message =>
          <li key={`${field}-${message}`}>{fieldLabels[field] || field.replaceAll("_", " ")} · {message}</li>) ?? [])}
      </ul>
    </div>}
  </form>;
}

export function SwitchField({ name, label, checked }: { name: string; label: string; checked: boolean }) {
  return <label className={styles.fieldSwitch}>
    <input name={name} type="checkbox" role="switch" defaultChecked={checked} />
    <span className={styles.switchTrack} aria-hidden="true" />
    {label}
  </label>;
}

export function Field({ name, label, value, type = "text", required = true, rows, markup = false, autoComplete, maxLength }: {
  name: string; label: string; value?: string | null; type?: string; required?: boolean; rows?: number; markup?: boolean; autoComplete?: string; maxLength?: number;
}) {
  const id = useId();
  const [preview, setPreview] = useState(value ?? "");
  return <div className={styles.field}>
    <label htmlFor={id}>{label}</label>
    {rows
      ? <textarea id={id} name={name} rows={rows} defaultValue={value ?? ""} required={required} maxLength={maxLength ?? 6000}
        onChange={markup ? event => setPreview(event.target.value) : undefined} />
      : <input id={id} name={name} type={type} defaultValue={value ?? ""} required={required} autoComplete={autoComplete} maxLength={maxLength ?? (name === "password" ? 1024 : 2000)}
        onChange={markup ? event => setPreview(event.target.value) : undefined} />}
    {markup && <p className={styles.markup}>{renderMarkup(preview)}</p>}
  </div>;
}
