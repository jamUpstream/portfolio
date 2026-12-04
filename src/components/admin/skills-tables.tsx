"use client";

import { saveGroup, saveSkill } from "@/lib/admin/actions";
import styles from "@/app/admin/admin.module.css";
import { ActionForm, Field } from "./form";
import { AdminDialog } from "./dialog";
import { DeleteRowDialog } from "./row-controls";
import { ReorderTable } from "./reorder-table";

type Skill = { id: string; name: string; tag: string | null };
type Group = { id: string; title: string; skills: Skill[] };

function SkillDialog({ groupId, skill }: { groupId: string; skill?: Skill }) {
  return <AdminDialog label={skill ? "Edit" : "Add skill"} title={skill ? "Edit skill" : "Add skill"} primary={!skill}>
    <ActionForm action={saveSkill} submit={skill ? "Save skill" : "Add skill"}>
      <input type="hidden" name="group_id" value={groupId} />
      {skill && <input type="hidden" name="id" value={skill.id} />}
      <Field name="name" label="Skill name" value={skill?.name} maxLength={200} />
      <Field name="tag" label="Tag" value={skill?.tag} required={false} />
    </ActionForm>
  </AdminDialog>;
}

function GroupDialog({ group }: { group?: Group }) {
  return <AdminDialog label={group ? "Edit" : "Add group"} title={group ? "Edit skill group" : "Add group"} primary={!group} wide={Boolean(group)}>
    <ActionForm action={saveGroup} submit={group ? "Save group" : "Add group"}>
      {group && <input type="hidden" name="id" value={group.id} />}
      <Field name="title" label="Group name" value={group?.title} maxLength={200} />
    </ActionForm>
    {group && <section className={styles.panel}>
      <div className={styles.sectionHeader}>
        <h3>Skills</h3>
        <SkillDialog groupId={group.id} />
      </div>
      <ReorderTable collection="skills" label="Skills in this group" rows={group.skills} name={skill => skill.name}
        columns={[
          { label: "Skill", content: skill => skill.name },
          { label: "Tag", content: skill => skill.tag || "—" },
        ]}
        actions={skill => <>
          <SkillDialog groupId={group.id} skill={skill} />
          <DeleteRowDialog id={skill.id} collection="skills" name={skill.name} />
        </>} empty="Add a skill to this group." />
    </section>}
  </AdminDialog>;
}

export function SkillsTables({ groups }: { groups: Group[] }) {
  return <>
    <div className={styles.title}><h1>Skills</h1><GroupDialog /></div>
    <ReorderTable collection="skill_groups" label="Skill groups" rows={groups} name={group => group.title}
      columns={[
        { label: "Group", content: group => group.title },
        { label: "Skills", content: group => group.skills.length },
      ]}
      actions={group => <>
        <GroupDialog group={group} />
        <DeleteRowDialog id={group.id} collection="skill_groups" name={group.title} />
      </>} empty="Add a group to organize your skills." />
  </>;
}
