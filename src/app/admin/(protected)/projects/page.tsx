import Link from "next/link";
import { redirect } from "next/navigation";
import { ActionForm } from "@/components/admin/form";
import { ProjectsTable } from "@/components/admin/projects-table";
import { retryMediaCleanup } from "@/lib/admin/actions";
import { administrator } from "@/lib/supabase/server";
import styles from "../../admin.module.css";

export default async function Projects({ searchParams }: { searchParams: Promise<{ new?: string }> }) {
  const db = await administrator();
  if (!db) redirect("/admin/login");
  if ((await searchParams).new === "1") redirect("/admin/projects/new");
  const [projects, queue] = await Promise.all([
    db.from("projects").select("id,slug,name,tag,published").order("sort_order").order("id"),
    db.from("media_cleanup").select("image_path").lte("not_before", new Date().toISOString()).limit(1),
  ]);
  if (projects.error || queue.error) throw new Error("Could not load projects.");
  return <>
    <div className={styles.title}>
      <h1>Projects</h1>
      <Link className={styles.button} data-primary="true" href="/admin/projects/new">New project</Link>
    </div>
    {!!queue.data.length && <div className={styles.panel}>
      <p>Some deleted screenshots still need to be removed from storage.</p>
      <ActionForm action={retryMediaCleanup} submit="Retry media cleanup" compact />
    </div>}
    <ProjectsTable projects={projects.data} />
  </>;
}
