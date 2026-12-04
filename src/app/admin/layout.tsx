import type { Metadata } from "next";
import type { CSSProperties } from "react";
import { Toaster } from "sonner";
import "../site.css";

export const metadata: Metadata = { title: "Portfolio admin", robots: { index: false, follow: false } };

const toastStyle = {
  "--normal-bg": "var(--bg)",
  "--normal-text": "var(--ink)",
  "--normal-border": "var(--line)",
} as CSSProperties;

export default function AdminLayout({ children }: { children: React.ReactNode }) {
  return <>
    {children}
    <Toaster closeButton containerAriaLabel="Admin notifications" style={toastStyle} />
  </>;
}
