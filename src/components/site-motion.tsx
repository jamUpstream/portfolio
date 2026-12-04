"use client";

import { usePathname, useRouter } from "next/navigation";
import { useEffect, useRef, type ReactNode } from "react";

const reducedMotion = "(prefers-reduced-motion: reduce)";
const finePointer = "(hover: hover) and (pointer: fine)";

export function SiteMotion({ children }: { children: ReactNode }) {
  const shell = useRef<HTMLDivElement>(null);
  const curtain = useRef<HTMLDivElement>(null);
  const cursor = useRef<HTMLDivElement>(null);
  const preview = useRef<HTMLDivElement>(null);
  const transition = useRef<{ path: string; timer: number; recovery: number } | null>(null);
  const path = usePathname();
  const router = useRouter();

  useEffect(() => {
    const { dataset } = document.documentElement;
    if (path !== "/") delete dataset.homeEntry;
    else if (!dataset.homeEntry || dataset.homeEntry === "pending") dataset.homeEntry = "playing";
    const site = shell.current;
    if (!site || !("IntersectionObserver" in window)) return;
    const observer = new IntersectionObserver(entries => {
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        entry.target.classList.add("in");
        observer.unobserve(entry.target);
      }
    }, { threshold: 0.15 });
    const preference = matchMedia(reducedMotion);
    function update() {
      observer.disconnect();
      site?.classList.toggle("motion-ready", !preference.matches);
      if (!preference.matches) site?.querySelectorAll(".rv,.project .line-mask").forEach(element => observer.observe(element));
    }
    update();
    preference.addEventListener("change", update);
    return () => { observer.disconnect(); preference.removeEventListener("change", update); };
  }, [path]);

  useEffect(() => {
    const overlay = curtain.current;
    const site = shell.current;
    if (!overlay || !site) return;
    function reset() {
      const active = transition.current;
      if (active) {
        clearTimeout(active.timer);
        clearTimeout(active.recovery);
      }
      transition.current = null;
      overlay?.classList.remove("cover", "show", "leave");
    }
    function navigate(event: MouseEvent) {
      if (event.defaultPrevented || event.button !== 0 || event.detail === 0 || event.metaKey || event.ctrlKey ||
        event.shiftKey || event.altKey || matchMedia(reducedMotion).matches) return;
      const link = (event.target as Element).closest<HTMLAnchorElement>("a[data-destination]");
      if (!link || link.target || link.origin !== location.origin || link.pathname === location.pathname) return;
      event.preventDefault();
      if (transition.current || !overlay) return;

      overlay.firstElementChild!.textContent = link.dataset.destination ?? "";
      overlay.classList.add("cover", "show");
      transition.current = {
        path: link.pathname,
        timer: window.setTimeout(() => router.push(link.pathname, { scroll: false }), 650),
        recovery: window.setTimeout(reset, 4500),
      };
    }
    site.addEventListener("click", navigate, true);
    window.addEventListener("popstate", reset);
    window.addEventListener("pageshow", reset);
    return () => {
      reset();
      site.removeEventListener("click", navigate, true);
      window.removeEventListener("popstate", reset);
      window.removeEventListener("pageshow", reset);
    };
  }, [router]);

  useEffect(() => {
    const active = transition.current;
    const overlay = curtain.current;
    if (!active || !overlay || active.path !== path) return;
    const frame = requestAnimationFrame(() => {
      window.scrollTo({ top: 0, behavior: "instant" });
      overlay.classList.remove("cover", "show");
      overlay.classList.add("leave");
    });
    const timer = window.setTimeout(() => {
      clearTimeout(active.recovery);
      overlay.classList.remove("leave");
      transition.current = null;
    }, 780);
    return () => { cancelAnimationFrame(frame); clearTimeout(timer); };
  }, [path]);

  useEffect(() => {
    const site = shell.current;
    const dot = cursor.current;
    const card = preview.current;
    if (!site || !dot || !card) return;
    const pointer = matchMedia(finePointer);
    const preference = matchMedia(reducedMotion);
    let frame = 0;
    let x = -100;
    let y = -100;
    let dotX = x;
    let dotY = y;
    let previewX = x;
    let previewY = y;
    let row: HTMLElement | null = null;
    let magnetic: HTMLElement | null = null;
    let magnetBounds: DOMRect | null = null;

    function draw() {
      dotX += (x - dotX) * 0.35;
      dotY += (y - dotY) * 0.35;
      previewX += (x - previewX) * 0.12;
      previewY += (y - previewY) * 0.12;
      if (dot && card) {
        dot.style.translate = `${dotX}px ${dotY}px`;
        if (row) card.style.translate = `${previewX + (x < innerWidth - 340 ? 190 : -190)}px ${previewY}px`;
      }
      frame = Math.abs(x - previewX) + Math.abs(y - previewY) > 0.5 ? requestAnimationFrame(draw) : 0;
    }
    function move(event: PointerEvent) {
      if (event.pointerType !== "mouse" || !pointer.matches || preference.matches || !site || !dot || !card) return;
      const target = event.target as Element;
      x = event.clientX;
      y = event.clientY;
      if (!site.classList.contains("pointer-active")) {
        dotX = previewX = x;
        dotY = previewY = y;
        site.classList.add("pointer-active");
      }
      dot.classList.toggle("big", Boolean(target.closest("a,button")));
      const nextRow = target.closest<HTMLElement>(".row[data-art]");
      if (row !== nextRow) {
        row = nextRow;
        card.classList.toggle("on", Boolean(row));
        if (row) {
          card.firstElementChild!.className = `art ${row.dataset.art}`;
          card.lastElementChild!.textContent = row.dataset.destination ?? "";
        }
      }
      const nextMagnet = target.closest<HTMLElement>("[data-mag]");
      if (magnetic !== nextMagnet) {
        magnetic?.style.removeProperty("transform");
        magnetic = nextMagnet;
        magnetBounds = magnetic?.getBoundingClientRect() ?? null;
      }
      if (magnetic && magnetBounds) {
        const { left, top, width, height } = magnetBounds;
        magnetic.style.transform = `translate(${(x - left - width / 2) * 0.3}px,${(y - top - height / 2) * 0.4}px)`;
      }
      if (!frame) frame = requestAnimationFrame(draw);
    }
    function clear() {
      site?.classList.remove("pointer-active");
      card?.classList.remove("on");
      magnetic?.style.removeProperty("transform");
      magnetic = row = null;
      cancelAnimationFrame(frame);
      frame = 0;
    }
    site.addEventListener("pointermove", move);
    site.addEventListener("pointerleave", clear);
    site.addEventListener("keydown", clear);
    preference.addEventListener("change", clear);
    pointer.addEventListener("change", clear);
    return () => {
      clear();
      site.removeEventListener("pointermove", move);
      site.removeEventListener("pointerleave", clear);
      site.removeEventListener("keydown", clear);
      preference.removeEventListener("change", clear);
      pointer.removeEventListener("change", clear);
    };
  }, [path]);

  return <div ref={shell} className="site-shell">
    <div ref={cursor} className="cur" aria-hidden="true" />
    <div ref={curtain} className="curtain" aria-hidden="true"><span /></div>
    <div ref={preview} className="peek" aria-hidden="true"><div className="art" /><div className="cap" /></div>
    {children}
  </div>;
}
