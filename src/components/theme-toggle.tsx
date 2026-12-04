"use client";

import { useSyncExternalStore, type MouseEvent, type ReactNode } from "react";

function subscribe(notify: () => void) {
  const preference = matchMedia("(prefers-color-scheme: dark)");
  function update() {
    let saved;
    try { saved = localStorage.getItem("theme"); } catch {}
    document.documentElement.dataset.theme = saved || (preference.matches ? "dark" : "light");
    notify();
  }
  preference.addEventListener("change", update);
  window.addEventListener("storage", update);
  window.addEventListener("portfolio-theme", notify);
  return () => {
    preference.removeEventListener("change", update);
    window.removeEventListener("storage", update);
    window.removeEventListener("portfolio-theme", notify);
  };
}

function applyTheme(theme: "light" | "dark") {
  document.documentElement.dataset.theme = theme;
  try { localStorage.setItem("theme", theme); } catch {}
  window.dispatchEvent(new Event("portfolio-theme"));
}

async function toggle(event: MouseEvent<HTMLButtonElement>) {
  const root = document.documentElement;
  const theme = root.dataset.theme === "dark" ? "light" : "dark";
  const curtain = document.getElementById("theme-curtain");
  if (curtain?.matches(".cover, .leave")) return;
  if (!curtain?.firstElementChild || !curtain.getAnimations || event.detail === 0 || matchMedia("(prefers-reduced-motion: reduce)").matches) {
    applyTheme(theme);
    return;
  }

  const palette = getComputedStyle(root);
  curtain.style.setProperty("--curtain-bg", palette.getPropertyValue("--inv-bg"));
  curtain.style.setProperty("--curtain-ink", palette.getPropertyValue("--inv-ink"));
  curtain.firstElementChild.textContent = theme === "dark" ? "Dark mode" : "Light mode";
  curtain.classList.add("cover", "show");
  try {
    await curtain.getAnimations()[0]?.finished.catch(() => {});
    applyTheme(theme);
    curtain.classList.replace("cover", "leave");
    curtain.classList.remove("show");
    await curtain.getAnimations()[0]?.finished.catch(() => {});
  } finally {
    curtain.classList.remove("cover", "show", "leave");
    curtain.style.removeProperty("--curtain-bg");
    curtain.style.removeProperty("--curtain-ink");
    curtain.firstElementChild.textContent = "";
  }
}

export function ThemeToggle({ className = "toggle", children = <i /> }: { className?: string; children?: ReactNode }) {
  const dark = useSyncExternalStore(subscribe, () => document.documentElement.dataset.theme === "dark", () => false);
  return <button type="button" className={className} aria-label="Dark mode" aria-pressed={dark} onClick={toggle}>{children}</button>;
}
