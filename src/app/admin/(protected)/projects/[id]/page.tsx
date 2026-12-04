import { notFound, redirect } from "next/navigation";
import { ProjectEditor, type EditableProject } from "@/components/admin/project-editor";
import { AdminDialog } from "@/components/admin/dialog";
import { ScreenshotsTable } from "@/components/admin/screenshots-table";
import { ScreenshotUpload } from "@/components/admin/screenshot-upload";
import { id as idSchema } from "@/lib/admin/schemas";
import { administrator } from "@/lib/supabase/server";
import { mediaUrl } from "@/lib/supabase/config";
import styles from "../../../admin.module.css";

export default async function EditProject({ params, searchParams }: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ addScreenshots?: string }>;
}) {
  const db = await administrator();
  if (!db) redirect("/admin/login");
  const { id } = await params;
  if (!idSchema.safeParse(id).success) notFound();
  const [project, screens] = await Promise.all([
    db.from("projects").select("*").eq("id", id).maybeSingle(),
    db.from("project_screens").select("id,image_path,alt,caption").eq("project_id", id).order("sort_order").order("id"),
  ]);
  if (project.error || screens.error) throw new Error("Could not load the project.");
  if (!project.data) notFound();
  const first = screens.data[0];
  const addScreenshots = (await searchParams).addScreenshots === "1";
  return <>
    <ProjectEditor project={project.data as EditableProject} currentYear={new Date().getUTCFullYear()}
      firstShot={first ? { ...first, src: mediaUrl(first.image_path) } : undefined} />
    <section id="project-screenshots" className={styles.panel}>
      <div className={styles.sectionHeader}>
        <h2>Screenshots</h2>
        <AdminDialog label="Add screenshots" initialOpen={addScreenshots}><ScreenshotUpload projectId={id} /></AdminDialog>
      </div>
      <ScreenshotsTable screens={screens.data.map(({ id, image_path, alt, caption }) => ({ id, src: mediaUrl(image_path), alt, caption }))} />
    </section>
  </>;
}
