"use client";

import Image from "next/image";
import { createContext, useContext, useRef, useState, type ReactNode } from "react";

type Screenshot = { src: string; alt: string; caption: string | null };
const OpenScreenshot = createContext<((index: number) => void) | null>(null);

export function ScreenshotTrigger({ index, label }: { index: number; label: string }) {
  const open = useContext(OpenScreenshot);
  return <button type="button" className="screenshot-trigger" aria-label={`Enlarge ${label}`} aria-haspopup="dialog"
    onClick={event => {
      event.currentTarget.focus({ preventScroll: true });
      open?.(index);
    }}>
    <svg aria-hidden="true" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5">
      <path d="M8 4H4v4m12-4h4v4M4 16v4h4m12-4v4h-4" />
    </svg>
  </button>;
}

export function ProjectLightbox({ shots, children }: { shots: Screenshot[]; children: ReactNode }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const closeButton = useRef<HTMLButtonElement>(null);
  const touchStart = useRef<{ id: number; x: number; y: number } | null>(null);
  const [index, setIndex] = useState<number | null>(null);
  const shot = index === null ? null : shots[index];
  const multiple = shots.length > 1;

  function open(next: number) {
    setIndex(next);
    dialog.current?.showModal();
    closeButton.current?.focus();
  }

  function move(offset: number) {
    setIndex(current => current === null ? current : (current + offset + shots.length) % shots.length);
  }

  if (!shots.length) return children;
  return <OpenScreenshot.Provider value={open}>
    {children}
    <dialog ref={dialog} className="project-lightbox" aria-label="Project screenshots" onClose={() => {
      setIndex(null);
      touchStart.current = null;
    }} onKeyDown={event => {
      if (!multiple || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
      if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return;
      event.preventDefault();
      move(event.key === "ArrowLeft" ? -1 : 1);
    }}>
      <div className="lightbox-header">
        <span className="label" role="status">{index === null ? "" : `Screenshot ${index + 1} of ${shots.length}`}</span>
        <button ref={closeButton} type="button" className="lightbox-control" aria-label="Close screenshot" onClick={() => dialog.current?.close()}>
          <svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5"><path d="m6 6 12 12M18 6 6 18" /></svg>
        </button>
      </div>
      <div className="lightbox-image" onClick={event => {
        if (event.target === event.currentTarget) dialog.current?.close();
      }} onPointerDown={event => {
        if (multiple && event.pointerType === "touch" && event.isPrimary) touchStart.current = { id: event.pointerId, x: event.clientX, y: event.clientY };
        else touchStart.current = null;
      }} onPointerCancel={() => { touchStart.current = null; }} onPointerUp={event => {
        const start = touchStart.current;
        touchStart.current = null;
        if (!start || start.id !== event.pointerId) return;
        const dx = event.clientX - start.x;
        if (Math.abs(dx) >= 45 && Math.abs(dx) > Math.abs(event.clientY - start.y)) move(dx < 0 ? 1 : -1);
      }}>
        {shot && <Image key={shot.src} src={shot.src} alt={shot.alt} width={1600} height={1000} unoptimized draggable={false} />}
      </div>
      {(multiple || shot?.caption) && <div className="lightbox-footer">
        {multiple && <button type="button" className="lightbox-control" aria-label="Previous screenshot" onClick={() => move(-1)}>
          <svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5"><path d="M19 12H5m6 6-6-6 6-6" /></svg>
        </button>}
        <p>{shot?.caption}</p>
        {multiple && <button type="button" className="lightbox-control" aria-label="Next screenshot" onClick={() => move(1)}>
          <svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5"><path d="M5 12h14m-6-6 6 6-6 6" /></svg>
        </button>}
      </div>}
    </dialog>
  </OpenScreenshot.Provider>;
}
