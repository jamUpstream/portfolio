import { createClient } from "@supabase/supabase-js";
import { unstable_cache } from "next/cache";
import { cache } from "react";
import { seedExperience, seedProjects, seedSettings, seedSkillGroups, type Project } from "./seed";
import { supabaseConfig } from "./supabase/config";

export const portfolioTag = "portfolio";
type Portfolio = {
  settings: typeof seedSettings;
  projects: Project[];
  experience: typeof seedExperience;
  skillGroups: { title: string; skills: { name: string; tag: string | null }[] }[];
};

const getPublishedPortfolio = unstable_cache(async (config: ReturnType<typeof supabaseConfig>): Promise<Portfolio> => {
  if (!config) return { settings: seedSettings, projects: seedProjects, experience: seedExperience, skillGroups: seedSkillGroups };

  const supabase = createClient(config.url, config.key, { auth: { persistSession: false, autoRefreshToken: false } });
  const [settings, projects, experience, groups] = await Promise.all([
    supabase.from("site_settings").select("*").eq("id", 1).single(),
    supabase.from("projects").select("*, screens:project_screens(image_path, alt, caption)")
      .eq("published", true).order("sort_order").order("id")
      .order("sort_order", { referencedTable: "screens" }).order("id", { referencedTable: "screens" }),
    supabase.from("experience").select("period,title,description").order("sort_order").order("id"),
    supabase.from("skill_groups").select("title,skills(name,tag)").order("sort_order").order("id")
      .order("sort_order", { referencedTable: "skills" }).order("id", { referencedTable: "skills" }),
  ]);
  const error = settings.error || projects.error || experience.error || groups.error;
  if (error) throw new Error("Failed to read portfolio data", { cause: error });

  return {
    settings: {
      ...seedSettings,
      ...settings.data,
      browser_title: settings.data.browser_title ?? seedSettings.browser_title,
      studio_url: settings.data.studio_url ?? "",
      github_url: settings.data.github_url ?? "",
      linkedin_url: settings.data.linkedin_url ?? "",
      resume_url: settings.data.resume_url ?? "",
    },
    projects: (projects.data ?? []) as Project[],
    experience: experience.data ?? [],
    skillGroups: groups.data ?? [],
  };
}, [portfolioTag], { tags: [portfolioTag], revalidate: 300 });

export const getPortfolio = cache(() => getPublishedPortfolio(supabaseConfig()));
