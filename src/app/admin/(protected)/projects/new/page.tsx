import { ProjectEditor } from "@/components/admin/project-editor";

export default function NewProject() {
  return <ProjectEditor currentYear={new Date().getUTCFullYear()} />;
}
