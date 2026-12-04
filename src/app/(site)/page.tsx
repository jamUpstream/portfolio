import Link from "next/link";
import { AboutPortrait } from "@/components/about-portrait";
import { Arrow, Footer, pad } from "@/components/site";
import { getPortfolio } from "@/lib/data";
import { delay, renderMarkup } from "@/lib/markup";

export async function generateMetadata(): Promise<Metadata> {
  const { settings } = await getPortfolio();
  return { title: { absolute: settings.browser_title }, alternates: { canonical: "/" } };
}

export default async function Home() {
  const { settings, projects, skillGroups, experience } = await getPortfolio();
  return (
    <>
      <main id="main" tabIndex={-1}>
        <section className="hero wrap">
          <h1>{renderMarkup(settings.hero_headline, true)}</h1>
          <div className="rule-wrap"><div className="rule" /></div>
          <div className="hero-meta">
            <span className="label rv" style={delay(0.9)}>Intro</span>
            <p className="rv" style={delay(1)}>{settings.hero_intro}</p>
            {settings.availability_on && <div className="status rv" style={delay(1.1)}><span className="dot" /><span className="label">{settings.availability_text}</span></div>}
            <div className="scroll-cue label rv" style={delay(1.2)}>Scroll <Arrow direction="down" /></div>
          </div>
        </section>
        <section id="work" className="wrap" aria-label="Selected work">
          <div className="sec-head"><span className="label rv">Selected work</span><h2 className="rv">{renderMarkup(settings.work_heading)}</h2></div>
          <div className="work-list">
            {projects.map((project, index) => (
              <Link className="row rv" href={`/work/${project.slug}`} key={project.slug} data-destination={project.name} data-art={project.art} style={delay(index * 0.06)}>
                <span className="label">{pad(index + 1)}</span><span className="t">{project.name}</span>
                <span className="label tags">{project.tag}</span><span className="label yr">{project.year}</span><span className="arrow"><Arrow /></span>
              </Link>
            ))}
          </div>
        </section>
        <section id="about" className="wrap" aria-labelledby="about-label">
          <div className="about">
            <div className="about-profile">
              <h2 id="about-label" className="rv">{settings.about_heading}</h2>
              {settings.about_portrait_url && <AboutPortrait src={settings.about_portrait_url}
                alt={settings.about_portrait_alt || "Portrait of James Tercenio"} />}
              <div className="about-bio">
                <p className="rv">{settings.about_background}</p>
                <p className="rv">{renderMarkup(settings.about_lead)}</p>
              </div>
            </div>
            <div className="skills">
              {skillGroups.map(({ title, skills }, index) => (
                <div className="rv" key={title} style={delay(index * 0.1)}>
                  <h3 className="label">{title}</h3>
                  <ul>{skills.map(({ name, tag }) => <li key={name}>{name}<span className="label">{tag}</span></li>)}</ul>
                </div>
              ))}
            </div>
          </div>
        </section>
        <section id="experience" className="wrap" aria-label="Experience">
          <div className="sec-head"><span className="label rv">Experience</span><h2 className="rv">{renderMarkup(settings.experience_heading)}</h2></div>
          <div className="tl">
            {experience.map(({ period, title, description }) => <div className="tl-item rv" key={title}><span className="label">{period}</span><h3>{title}</h3><p>{description}</p></div>)}
          </div>
        </section>
      </main>
      <Footer settings={settings} />
    </>
  );
}
import type { Metadata } from "next";
