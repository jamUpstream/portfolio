"use client";

import Image from "next/image";
import styles from "@/app/admin/admin.module.css";
import { ReorderTable } from "./reorder-table";
import { DeleteRowDialog } from "./row-controls";
import { ScreenshotDetails } from "./screenshot-details";

type Screenshot = { id: string; src: string; alt: string; caption: string | null };

export function ScreenshotsTable({ screens }: { screens: Screenshot[] }) {
  return <ReorderTable collection="project_screens" label="Project screenshots" rows={screens} name={screen => screen.alt}
    columns={[
      { label: "Screenshot and alt text", content: screen => <div className={styles.screenshotSummary}>
        <div className={styles.thumbnail}><Image src={screen.src} alt="" sizes="80px" fill /></div>
        <span>{screen.alt}</span>
      </div> },
      { label: "Caption", content: screen => screen.caption || "No caption" },
    ]}
    actions={screen => <>
      <ScreenshotDetails screen={screen} />
      <DeleteRowDialog id={screen.id} name={`screenshot ${screen.alt}`} collection="project_screens" />
    </>} empty="Add screenshots to show the project in use." />
}
