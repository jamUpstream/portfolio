import { redirect } from "next/navigation";
import { ExperienceTable } from "@/components/admin/experience-table";
import { administrator } from "@/lib/supabase/server";

export default async function Experience() {
  const db = await administrator();
  if (!db) redirect("/admin/login");
  const { data: experience, error } = await db.from("experience").select("id,period,title,description").order("sort_order").order("id");
  if (error) throw new Error("Could not load experience.");

  return <ExperienceTable entries={experience} />;
}
