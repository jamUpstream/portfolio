"use client";

import { saveExperience } from "@/lib/admin/actions";
import styles from "@/app/admin/admin.module.css";
import { ActionForm, Field } from "./form";
import { AdminDialog } from "./dialog";
import { DeleteRowDialog } from "./row-controls";
import { ReorderTable } from "./reorder-table";

type Entry = { id: string; period: string; title: string; description: string };

function ExperienceDialog({ entry }: { entry?: Entry }) {
  return <AdminDialog label={entry ? "Edit" : "Add experience"} title={entry ? "Edit experience" : "Add experience"} primary={!entry}>
    <ActionForm action={saveExperience} submit={entry ? "Save changes" : "Add experience"}>
      {entry && <input type="hidden" name="id" value={entry.id} />}
      <Field name="title" label="Title" value={entry?.title} />
      <Field name="period" label="Period" value={entry?.period} />
      <Field name="description" label="Description" value={entry?.description} rows={5} />
    </ActionForm>
  </AdminDialog>;
}

export function ExperienceTable({ entries }: { entries: Entry[] }) {
  return <>
    <div className={styles.title}>
      <h1>Experience</h1>
      <ExperienceDialog />
    </div>
    <ReorderTable collection="experience" label="Experience entries" rows={entries} name={entry => entry.title}
      columns={[
        { label: "Title", className: styles.tableTitle, content: entry => entry.title },
        { label: "Period", className: styles.tablePeriod, content: entry => entry.period },
        { label: "Description", className: styles.tableDetail, content: entry => <p className={styles.tableDescription}>{entry.description}</p> },
      ]}
      actions={entry => <>
        <ExperienceDialog entry={entry} />
        <DeleteRowDialog id={entry.id} collection="experience" name={entry.title} />
      </>} empty="Add an experience entry to show it on your portfolio." />
  </>;
}
