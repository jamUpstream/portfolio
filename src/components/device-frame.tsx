import Image from "next/image";
import type { ReactNode } from "react";
import { projectLink } from "@/lib/project-link";
import type { Project } from "@/lib/seed";

type Wireframe = "capture" | "notes" | "search" | "type" | "result";
export type FrameShot = { caption: string | null; alt: string; src?: string; wireframe?: Wireframe };

const phoneShots: [Wireframe, string][] = [
  ["capture", "Quick capture"], ["notes", "All notes"], ["search", "Search and tags"], ["notes", "Reminders"], ["capture", "Dark mode"],
];
const browserShots: [Wireframe, string][] = [["type", "Test in progress"], ["result", "Results screen"], ["type", "Mode picker"]];

export function placeholderShots(project: Project): FrameShot[] {
  const reversed: Wireframe[] = ["notes", "capture", "search", "capture", "notes"];
  const templates = project.device === "phone" ? phoneShots : browserShots;
  return templates.map(([shape, name], index) => ({
    wireframe: project.slug === "zest" && project.device === "phone" ? reversed[index] : shape,
    caption: ["blip", "keysmash"].includes(project.slug) ? name : `Screen ${index + 1}`,
    alt: "",
  }));
}

function Bar({ width, height = 8, shape = "" }: { width: string; height?: number; shape?: string }) {
  return <i className={`b ${shape}`} style={{ width, height }} />;
}

function Card({ widths }: { widths: string[] }) {
  return <div className="card">
    {widths.map((width, index) => <Bar key={index} width={width} height={index === 0 ? 10 : 8} shape={index === 0 ? "k" : ""} />)}
    <div className="row2 wire-pills"><Bar width="34px" height={14} shape="pill" /><Bar width="44px" height={14} shape="pill" /></div>
  </div>;
}

function Placeholder({ type }: { type?: Wireframe }) {
  if (type === "capture") return <div className="ui" aria-hidden="true">
    <div className="row2"><Bar width="18px" height={18} shape="r" /><Bar width="36px" height={14} shape="pill" /></div>
    <div className="big wire-capture">Pick up<br />the keys<span className="caret" /></div><Bar width="88%" /><Bar width="72%" />
    <div className="row2 wire-bottom">{[0, 1, 2].map(index => <Bar key={index} width="44px" height={16} shape="pill" />)}</div>
  </div>;
  if (type === "search") return <div className="ui" aria-hidden="true">
    <div className="row2 wire-search"><Bar width="46%" shape="k" /><Bar width="12px" height={12} shape="r" /></div><Bar width="30%" />
    {[["64%", "90%", "54%"], ["48%", "86%", "70%"], ["72%", "80%", "58%"]].map(widths => <Card key={widths[0]} widths={widths} />)}
  </div>;
  if (type === "type") return <div className="ui wire-type" aria-hidden="true">
    <div className="row2"><Bar width="20%" height={10} shape="k" /><Bar width="30%" height={10} /></div>
    <div className="wire-text"><span>the quick brown fox jumps</span> over the lazy<br />dog while the <span className="caret" />quiet river runs</div>
  </div>;
  if (type === "result") return <div className="ui wire-result" aria-hidden="true">
    <div className="big">92</div><span>WPM · 98% ACC</span><div className="wire-chart">{[30, 44, 38, 60, 52, 70, 64].map(height => <i key={height} className="b k" style={{ height: `${height}%` }} />)}</div>
  </div>;
  return <div className="ui" aria-hidden="true">
    <div className="row2"><Bar width="40%" height={14} shape="k" /><Bar width="20px" height={20} shape="r" /></div>
    {[["70%", "92%", "60%"], ["52%", "88%", "74%"], ["78%", "90%", "48%"], ["60%", "84%", "66%"]].map(widths => <Card key={widths[0]} widths={widths} />)}
    <div className="fab" />
  </div>;
}

export function DeviceFrame({ project, shot, priority = false, action }: { project: Project; shot: FrameShot; priority?: boolean; action?: ReactNode }) {
  const destination = projectLink(project.browser_url);
  const frameLabel = destination?.host || project.browser_url || project.name;
  return <div className={`frame ${project.device}`}>
    {project.device !== "phone" && <div className="bar" aria-hidden="true">
      <i /><i /><i /><span className={project.device === "browser" ? "url" : "ttl"}>{frameLabel}</span>
    </div>}
    <div className="screen">
      {shot.src ? <Image src={shot.src} alt={shot.alt} fill preload={priority}
        sizes={project.device === "phone" ? "(max-width: 819px) 80vw, 300px" : "(max-width: 819px) 90vw, 960px"} />
        : <Placeholder type={shot.wireframe} />}
    </div>
    {action}
  </div>;
}
