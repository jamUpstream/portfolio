"use client";

import Link from "next/link";
import { useRef, useState } from "react";
import { DeviceFrame, placeholderShots, type FrameShot } from "@/components/device-frame";
import { saveProject } from "@/lib/admin/actions";
import { arts, devices } from "@/lib/admin/schemas";
import { normalizeProjectLink, projectLink } from "@/lib/project-link";
import { projectSlug } from "@/lib/project-slug";
import type { Project } from "@/lib/seed";
import { ActionForm, Field, SwitchField } from "./form";
import { AdminDialog } from "./dialog";
import styles from "@/app/admin/admin.module.css";

export type EditableProject = Project & { id: string; published: boolean; updated_at: string };

const blank: Project = {
  name: "", slug: "", tag: "", year: "", pitch: "", role: "", stack: "", platform: "",
  overview_1: "", overview_2: null, highlights: [], device: "phone", browser_url: null, art: "p1",
};

const platforms = [
  "Web", "iOS", "Android", "iOS & Android", "Web, iOS & Android",
  "Windows", "macOS", "Linux", "Windows, macOS & Linux",
];

export function ProjectEditor({ project, firstShot, currentYear }: {
  project?: EditableProject; firstShot?: FrameShot; currentYear: number;
}) {
  const initial = project || blank;
  const year = initial.year || String(currentYear);
  const years = Array.from({ length: currentYear + 5 - 1990 + 1 }, (_, index) => String(currentYear + 5 - index));
  const [name, setName] = useState(initial.name);
  const slug = project?.slug ?? projectSlug(name);
  const [device, setDevice] = useState(initial.device);
  const [art, setArt] = useState(initial.art);
  const existingLink = projectLink(initial.browser_url);
  const [destination, setDestination] = useState(existingLink?.href ?? "");
  const [browserLabel, setBrowserLabel] = useState(existingLink ? "" : initial.browser_url ?? "");
  const [highlights, setHighlights] = useState(initial.highlights.map((value, key) => ({ key: String(key), value })));
  const highlightFields = useRef<HTMLFieldSetElement>(null);
  const [headerActions, setHeaderActions] = useState<HTMLDivElement | null>(null);
  const preview = { ...initial, name, slug, device, art, browser_url: normalizeProjectLink(destination) ?? browserLabel };

  return <>
    <div className={styles.title}>
      <div className={styles.projectEditorHeading}>
        <Link className={styles.backLink} href="/admin/projects">
          <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" aria-hidden="true">
            <path d="M13 8H3m0 0 4-4M3 8l4 4" />
          </svg>
          Back to projects
        </Link>
        <h1>{project?.name ?? "New project"}</h1>
      </div>
      <div className={`${styles.actions} ${styles.projectEditorActions}`} ref={setHeaderActions}>
        {project?.published && <Link className={styles.button} href={`/work/${project.slug}`} target="_blank" rel="noopener">
          View live
        </Link>}
      </div>
    </div>
    <div className={styles.split}>
      <ActionForm action={saveProject} submit={project ? "Save project" : "Create project"} submitTo={headerActions}
        alternateSubmit={project ? undefined : { label: "Create and add screenshots", name: "after_create", value: "screenshots" }} warn>
        {project && <><input type="hidden" name="id" value={project.id} /><input type="hidden" name="updated_at" value={project.updated_at} /></>}
        <div className={styles.columns}>
          <label className={styles.field}><span>Name</span><input name="name" required maxLength={200} value={name}
            onChange={event => setName(event.target.value)} /></label>
          <label className={styles.field}><span>Slug</span><input value={slug} disabled /></label>
          <input type="hidden" name="slug" value={slug} />
          <Field name="tag" label="Tag" value={initial.tag} />
          <label className={`${styles.field} ${styles.selectField}`}>
            <span>Year</span>
            <select name="year" defaultValue={year} required>
              {!years.includes(year) && <option value={year}>{year}</option>}
              {years.map(option => <option key={option} value={option}>{option}</option>)}
            </select>
          </label>
          <Field name="role" label="Role" value={initial.role} />
          <label className={`${styles.field} ${styles.selectField}`}>
            <span>Platform</span>
            <select name="platform" defaultValue={initial.platform} required>
              <option value="" disabled>Select a platform</option>
              {initial.platform && !platforms.includes(initial.platform) &&
                <option value={initial.platform}>{initial.platform}</option>}
              {platforms.map(option => <option key={option} value={option}>{option}</option>)}
            </select>
          </label>
        </div>
        <Field name="stack" label="Stack" value={initial.stack} />
        <Field name="pitch" label="Pitch" value={initial.pitch} />
        <div className={styles.field}>
          <label htmlFor="project-link">Project link</label>
          <input id="project-link" name="project_link" type="text" inputMode="url" maxLength={2048}
            aria-describedby="project-link-help" value={destination} onChange={event => setDestination(event.target.value)} />
          <small id="project-link-help">Optional. Enter a website domain or paste a hosted file or app store link.</small>
        </div>
        <Field name="overview_1" label="First overview paragraph" value={initial.overview_1} rows={4} />
        <Field name="overview_2" label="Second overview paragraph" value={initial.overview_2} rows={4} required={false} />
        <fieldset className={styles.group} ref={highlightFields}>
          <legend className={styles.groupLegend}>Highlights</legend>
          <div className={styles.highlights}>
            {highlights.map(({ key, value }, index) => <div key={key}>
              <label className={styles.field}><span>Highlight {index + 1}</span><input name="highlights" maxLength={200} defaultValue={value} /></label>
              <AdminDialog label={`Remove highlight ${index + 1}`} title={`Remove highlight ${index + 1}?`}
                triggerContent="Remove" destructive confirm={{ label: "Remove", run: () => {
                  highlightFields.current?.form?.dispatchEvent(new Event("input", { bubbles: true }));
                  setHighlights(current => current.filter(item => item.key !== key));
                } }}>
                <p>This highlight will be removed when you save the project.</p>
              </AdminDialog>
            </div>)}
            <button type="button" className={styles.button} disabled={highlights.length >= 24}
              onClick={() => setHighlights([...highlights, { key: crypto.randomUUID(), value: "" }])}>Add highlight</button>
          </div>
        </fieldset>
        <fieldset className={styles.choices}>
          <legend>Device</legend>
          {devices.map(value => <label className={styles.choice} key={value}><input type="radio" name="device" value={value}
            checked={value === device} onChange={() => setDevice(value)} />{value}</label>)}
        </fieldset>
        {device !== "phone" && !destination.trim() && <label className={styles.field}><span>Browser address or window title</span>
          <input maxLength={200} value={browserLabel} onChange={event => setBrowserLabel(event.target.value)} />
        </label>}
        <input type="hidden" name="browser_url" value={browserLabel} />
        <fieldset className={styles.choices}>
          <legend>Background pattern</legend>
          {arts.map((value, index) => <label className={styles.choice} key={value} aria-label={`Pattern ${index + 1}`}>
            <input type="radio" name="art" value={value} checked={art === value} onChange={() => setArt(value)} />
            <span className={`${styles.pattern} art ${value}`} aria-hidden="true" />
          </label>)}
        </fieldset>
        <SwitchField name="published" label="Published" checked={project?.published ?? false} />
      </ActionForm>
      <div className={styles.editorPreview}>
        <h2 className={styles.groupLegend}>Device preview</h2>
        <div className={styles.preview}>
          <div className={`${styles.previewBackdrop} art ${art}`} aria-hidden="true" />
          <DeviceFrame project={preview} shot={firstShot ?? placeholderShots(preview)[0]} />
        </div>
      </div>
    </div>
  </>;
}
