import type { MetadataRoute } from "next";
import { getPortfolio } from "@/lib/data";
import { siteUrl } from "@/lib/site-url";

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const { projects } = await getPortfolio();
  return ["/", ...projects.map(project => `/work/${project.slug}`)].map(path => ({ url: new URL(path, siteUrl).href }));
}
