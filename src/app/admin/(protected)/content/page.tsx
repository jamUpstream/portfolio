import { redirect } from "next/navigation";
import { ContentForm } from "@/components/admin/content-form";
import { AdminDialog } from "@/components/admin/dialog";
import { JoinStudio, StudioAvatar } from "@/components/admin/studio-avatar";
import { studioHref } from "@/lib/project-link";
import { Field, SwitchField } from "@/components/admin/form";
import { PortraitPicker } from "@/components/admin/portrait-picker";
import { administrator } from "@/lib/supabase/server";
import { seedSettings } from "@/lib/seed";
import styles from "../../admin.module.css";

export default async function Content() {
  const db = await administrator();
  if (!db) redirect("/admin/login");
  const { data, error } = await db.from("site_settings").select("*").eq("id", 1).maybeSingle();
  if (error) throw new Error("Could not load site content.");
  const values = data ?? seedSettings;
  const studio = studioHref(values.studio_url);
  return <ContentForm>
    <p className={styles.helper}>Wrap words in *asterisks* to make them gray.</p>
    <fieldset className={`${styles.group} ${styles.contentFields}`}>
      <legend className={styles.groupLegend}>Browser tab</legend>
      <Field name="browser_title" label="Browser tab title" value={values.browser_title ?? seedSettings.browser_title} maxLength={200} />
    </fieldset>
    <fieldset className={`${styles.group} ${styles.contentFields}`}>
      <legend className={styles.groupLegend}>Portfolio Studio</legend>
      <Field name="studio_url" label="Studio URL" value={values.studio_url} required={false} maxLength={2048} />
      <p className={styles.helper}>Paste the live studio address to show “Explore in 3D” in the header. Clear this field to hide it.</p>
      <div className={styles.actions}>
        {studio && <AdminDialog label="Edit studio avatar" title="Your studio avatar" wide>
          <StudioAvatar href={studio} />
        </AdminDialog>}
        <JoinStudio />
      </div>
      {studio && <p className={styles.helper}>Saving in the avatar editor updates your public look immediately.</p>}
      <p id="studio-owner-hint" className={styles.helper}>Join as James opens jam-ownstudio.vercel.app in a new tab with your saved avatar.</p>
    </fieldset>
    <fieldset className={`${styles.group} ${styles.contentFields}`}>
      <legend className={styles.groupLegend}>Homepage intro</legend>
      <Field name="hero_headline" label="Hero headline" value={values.hero_headline} markup />
      <Field name="hero_intro" label="Intro" value={values.hero_intro} rows={3} />
      <Field name="availability_text" label="Availability text" value={values.availability_text} />
      <SwitchField name="availability_on" label="Show availability" checked={values.availability_on} />
    </fieldset>
    <fieldset className={`${styles.group} ${styles.contentFields}`}>
      <legend className={styles.groupLegend}>Selected work</legend>
      <Field name="work_heading" label="Work heading" value={values.work_heading} markup />
    </fieldset>
    <fieldset className={`${styles.group} ${styles.contentFields}`}>
      <legend className={styles.groupLegend}>About</legend>
      <Field name="about_heading" label="About heading" value={values.about_heading ?? seedSettings.about_heading} maxLength={200} />
      <div className={styles.columns}>
        <Field name="about_background" label="Background paragraph" value={values.about_background ?? seedSettings.about_background} rows={4} />
        <Field name="about_lead" label="Personal approach paragraph" value={values.about_lead} rows={4} markup />
      </div>
      <div className={styles.portraitFields}>
        <PortraitPicker key={values.about_portrait_url ?? ""} src={values.about_portrait_url} alt={values.about_portrait_alt} />
        <Field name="about_portrait_alt" label="Portrait alt text" value={values.about_portrait_alt} maxLength={200} required={false} />
      </div>
    </fieldset>
    <fieldset className={`${styles.group} ${styles.contentFields}`}>
      <legend className={styles.groupLegend}>Experience</legend>
      <Field name="experience_heading" label="Experience heading" value={values.experience_heading} markup />
    </fieldset>
    <fieldset className={`${styles.group} ${styles.contentFields}`}>
      <legend className={styles.groupLegend}>Contact and footer</legend>
      <Field name="contact_cta" label="Contact heading" value={values.contact_cta} markup />
      <div className={styles.columns}>
        <Field name="email" label="Contact email" type="email" value={values.email} />
        <Field name="location_text" label="Location" value={values.location_text} />
        <Field name="github_url" label="GitHub URL" type="url" value={values.github_url} required={false} />
        <Field name="linkedin_url" label="LinkedIn URL" type="url" value={values.linkedin_url} required={false} />
        <Field name="resume_url" label="Résumé URL" type="url" value={values.resume_url} required={false} />
      </div>
    </fieldset>
  </ContentForm>;
}
