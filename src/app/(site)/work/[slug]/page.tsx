import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { DeviceFrame } from "@/components/device-frame";
import { ProjectLightbox, ScreenshotTrigger } from "@/components/project-lightbox";
import { Arrow, Footer, pad } from "@/components/site";
import { getPortfolio } from "@/lib/data";
import { delay, renderMarkup } from "@/lib/markup";
import { projectLink } from "@/lib/project-link";
import { mediaUrl } from "@/lib/supabase/config";

type PageProps = { params: Promise<{ slug: string }> };

export async function generateStaticParams() {
  const { projects } = await getPortfolio();
  return projects.map(({ slug }) => ({ slug }));
}

export async function generateMetadata({ params }: PageProps): Promise<Metadata> {
  const { slug } = await params;
  const { projects } = await getPortfolio();
  const project = projects.find(item => item.slug === slug);
  if (!project) return { title: "Project unavailable" };
  const url = `/work/${project.slug}`;
  return {
    title: project.name,
    description: project.pitch,
    alternates: { canonical: url },
    openGraph: { title: project.name, description: project.pitch, type: "website", url, siteName: "James Tercenio" },
    twitter: { card: "summary_large_image", title: project.name, description: project.pitch, images: ["/opengraph-image"] },
  };
}

export default async function ProjectPage({ params }: PageProps) {
  const { slug } = await params;
  const { settings, projects } = await getPortfolio();
  const index = projects.findIndex(item => item.slug === slug);
  const project = projects[index];
  if (!project) notFound();

  const next = projects.length > 1 ? projects[(index + 1) % projects.length] : null;
  const shots = (project.screens ?? []).map(screen => ({
    ...screen, src: mediaUrl(screen.image_path),
  }));
  const hasScreenshots = shots.length > 0;
  const stageCount = project.device === "phone" ? 3 : 1;
  const destination = projectLink(project.browser_url);
  const screenshotTrigger = (shot: typeof shots[number], index: number) =>
    <ScreenshotTrigger index={index} label={shot.caption || shot.alt || `screenshot ${index + 1}`} />;
  const details = [["Role", project.role], ["Stack", project.stack], ["Platform", project.platform], ["Year", project.year]];
  return <>
    <main id="main" className="project wrap" tabIndex={-1}>
      <Link className="back label" href="/" data-destination="James Tercenio"><Arrow direction="back" /> All work</Link>
      <h1>{renderMarkup(project.name, true)}</h1>
      <p className="sub rv" style={delay(0.5)}>{project.pitch}</p>
      {destination && <a className="mag project-link rv" href={destination.href} target="_blank" rel="noopener">Open project <Arrow /></a>}
      <dl className="meta rv" style={delay(0.2)}>
        {details.map(([label, value]) => <div key={label}><dt className="label">{label}</dt><dd>{value}</dd></div>)}
      </dl>
      <ProjectLightbox shots={shots}>
        {hasScreenshots && <div className="stage rv">
          <div className={`art ${project.art}`} aria-hidden="true" />
          {shots.slice(0, stageCount).map((shot, index) => <DeviceFrame key={index} project={project} shot={shot} priority={index === 0} action={screenshotTrigger(shot, index)} />)}
        </div>}
        <div className="proj-body">
          <h2 className="label rv">Overview</h2>
          <div className="txt rv"><p>{project.overview_1}</p>{project.overview_2 && <p>{project.overview_2}</p>}</div>
          {!!project.highlights.length && <>
            <h2 className="highlight-label label rv">Highlights</h2>
            <ul className="hl">{project.highlights.map((highlight, index) => <li className="rv" key={index} style={delay(index * 0.07)}><span className="label">{pad(index + 1)}</span>{highlight}</li>)}</ul>
          </>}
        </div>
        {hasScreenshots && <div className="screens">
          <h2 className="label rv">Screens</h2>
          <div className={`gallery ${project.device === "phone" ? "phones" : ""}`}>
            {shots.map((shot, index) => <figure className="rv" key={index} style={delay(index * 0.1)}>
              <DeviceFrame project={project} shot={shot} action={screenshotTrigger(shot, index)} />
              <figcaption>
                <span className="label">{pad(index + 1)}{shot.caption ? ` · ${shot.caption}` : ""}</span>
                {shot.alt && shot.alt !== shot.caption && <p aria-hidden="true">{shot.alt}</p>}
              </figcaption>
            </figure>)}
          </div>
        </div>}
      </ProjectLightbox>
      {next && <Link className="next" href={`/work/${next.slug}`} data-destination={next.name}><span className="label">Next project</span><div className="t">{next.name} →</div></Link>}
    </main>
    <Footer settings={settings} project />
  </>;
}
