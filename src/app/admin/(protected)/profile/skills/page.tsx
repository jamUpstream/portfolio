import { redirect } from "next/navigation";
import { SkillsTables } from "@/components/admin/skills-tables";
import { administrator } from "@/lib/supabase/server";

export default async function Skills() {
  const db = await administrator();
  if (!db) redirect("/admin/login");
  const { data: groups, error } = await db.from("skill_groups").select("id,title,skills(id,name,tag)").order("sort_order").order("id")
    .order("sort_order", { referencedTable: "skills" }).order("id", { referencedTable: "skills" });
  if (error) throw new Error("Could not load skills.");
  return <SkillsTables groups={groups} />;
}
