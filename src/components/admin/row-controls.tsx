import { deleteRow } from "@/lib/admin/actions";
import type { collections } from "@/lib/admin/schemas";
import { ActionForm } from "./form";
import { AdminDialog } from "./dialog";

type Row = { id: string; collection: typeof collections[number]; name: string };

export function DeleteRowDialog({ id, collection, name }: Row) {
  return <AdminDialog label="Delete" title={`Delete ${name}?`} destructive>
    <ActionForm action={deleteRow} submit="Delete">
      <input type="hidden" name="id" value={id} /><input type="hidden" name="collection" value={collection} />
      <p>{collection === "skill_groups" ? "This permanently deletes the group and all of its skills." : "This permanently deletes the item."}</p>
    </ActionForm>
  </AdminDialog>;
}
