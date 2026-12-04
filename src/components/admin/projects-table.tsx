"use client";

import Link from "next/link";
import { setPublished } from "@/lib/admin/actions";
import styles from "@/app/admin/admin.module.css";
import { ActionForm } from "./form";
import { ReorderTable } from "./reorder-table";
import { DeleteRowDialog } from "./row-controls";

type ProjectRow = { id: string; slug: string; name: string; tag: string; published: boolean };

export function ProjectsTable({ projects }: { projects: ProjectRow[] }) {
  return <ReorderTable collection="projects" label="Portfolio projects" rows={projects} name={project => project.name}
    columns={[
      { label: "Project", content: project => <Link className={styles.tableLink} href={`/admin/projects/${project.id}`}>{project.name}</Link> },
      { label: "Tag", content: project => project.tag },
      { label: "Status", content: project => project.published ? "Published" : "Draft" },
    ]}
    actions={project => <>
      {project.published && <Link className={styles.button} href={`/work/${project.slug}`} target="_blank" rel="noopener">View live</Link>}
      <Link className={styles.button} href={`/admin/projects/${project.id}`}>Edit</Link>
      <ActionForm action={setPublished} submit={project.published ? "Unpublish" : "Publish"} compact>
        <input type="hidden" name="id" value={project.id} />
        <input type="hidden" name="published" value={String(!project.published)} />
      </ActionForm>
      <DeleteRowDialog id={project.id} name={project.name} collection="projects" />
    </>} empty="Your projects will appear here." />
}
