"use client";

import { useSyncExternalStore } from "react";

function subscribe(notify: () => void) {
  window.addEventListener("scroll", notify, { passive: true });
  return () => window.removeEventListener("scroll", notify);
}

export function BackToTop() {
  const visible = useSyncExternalStore(subscribe, () => window.scrollY >= 400, () => false);
  if (!visible) return null;

  return <button type="button" className="back-to-top" aria-label="Back to top" title="Back to top"
    onClick={event => {
      if (window.location.hash) {
        const url = new URL(window.location.href);
        url.hash = "";
        window.history.replaceState(null, "", url);
      }
      if (event.detail === 0) document.querySelector<HTMLElement>('main[tabindex="-1"]')?.focus({ preventScroll: true });
      const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
      window.scrollTo({ top: 0, behavior: reduced ? "instant" : "smooth" });
    }}>
    <svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5">
      <path d="M12 20V4m-6 6 6-6 6 6" />
    </svg>
  </button>;
}
