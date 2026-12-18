import Link from "next/link";
import { renderMarkup } from "@/lib/markup";
import { getPortfolio } from "@/lib/data";
import { studioHref } from "@/lib/project-link";
import type { seedSettings } from "@/lib/seed";
import { ThemeToggle } from "./theme-toggle";

export const pad = (value: number) => String(value).padStart(2, "0");

export function Arrow({ direction = "out" }: { direction?: "out" | "back" | "down" }) {
  const dimensions = { out: [18, 18], back: [18, 12], down: [12, 16] }[direction];
  const path = { out: "M4 14L14 4M6 4h8v8", back: "M17 6H1M5 1L1 6l4 5", down: "M6 1v13M1 9l5 5 5-5" }[direction];
  const [width, height] = dimensions;
  return <svg aria-hidden="true" width={width} height={height} viewBox={`0 0 ${width} ${height}`} fill="none" stroke="currentColor" strokeWidth="1.4"><path d={path} /></svg>;
}

export async function Header() {
  const { settings } = await getPortfolio();
  const local = process.env.NODE_ENV === "development";
  const preview = local || process.env.VERCEL_ENV === "preview";
  const studio = studioHref(settings.studio_url || (preview ? process.env.STUDIO_URL : undefined), local);
  return (
    <header className="site-header">
      <div className="wrap">
        <Link href="/" className="brand" data-destination="James Tercenio">James Tercenio</Link>
        <nav className="site-nav" aria-label="Portfolio">
          <Link href="/#work" className="hide-m">Work</Link>
          <Link href="/#about" className="hide-m">About</Link>
          <Link href="/#experience" className="hide-m">Experience</Link>
          <Link href="/#contact">Contact</Link>
          {studio && <a href={studio} className="studio-link">Explore in 3D</a>}
          <ThemeToggle />
        </nav>
      </div>
    </header>
  );
}

export function Footer({ settings, project = false }: { settings: typeof seedSettings; project?: boolean }) {
  const social = [["GitHub", settings.github_url], ["LinkedIn", settings.linkedin_url], ["Resume", settings.resume_url]].filter(([, url]) => url);
  const email = `mailto:${settings.email}`;
  return (
    <footer id="contact" className="site-footer">
      <div className="wrap">
        <span className="label">Contact</span>
        <a className="big-cta" href={email}>{renderMarkup(settings.contact_cta, false, true)}</a>
        {!project && <div className="contact-action"><a className="mag" href={email} data-mag>Send an email</a></div>}
        <div className="foot-row label">
          <span>© 2026 James Tercenio</span>
          {project ? <Link href="/" data-destination="James Tercenio">Back to home</Link> : <>
            {!!social.length && <span>{social.map(([name, url], index) => <span key={name}>{index > 0 && " / "}<a href={url}>{name}</a></span>)}</span>}
            <span>{settings.location_text}</span>
          </>}
        </div>
      </div>
    </footer>
  );
}
