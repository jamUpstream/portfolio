import { saveScreen } from "@/lib/admin/actions";
import { ActionForm, Field } from "./form";
import { AdminDialog } from "./dialog";

export function ScreenshotDetails({ screen }: {
  screen: { id: string; alt: string; caption: string | null };
}) {
  return <AdminDialog label="Edit details" title="Edit screenshot details">
    <ActionForm action={saveScreen} submit="Save details">
      <input type="hidden" name="id" value={screen.id} />
      <Field name="alt" label="Alt text" value={screen.alt} maxLength={200} />
      <Field name="caption" label="Caption" value={screen.caption} required={false} />
    </ActionForm>
  </AdminDialog>;
}
