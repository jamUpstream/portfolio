import { z } from "zod";
import type { administrator } from "@/lib/supabase/server";
import type { ActionResult } from "./result";

export async function studioOwnerEntry(db: Awaited<ReturnType<typeof administrator>>): Promise<ActionResult> {
  if (!db) return { ok: false, message: "Sign in again to join as James." };
  const { data, error } = await db.rpc("studio_owner_ticket");
  if (error || !z.uuid().safeParse(data).success) {
    return { ok: false, message: "Owner access is unavailable. Try again in a moment." };
  }

  // The public Studio link is editable. Only this deployment may receive an owner ticket.
  return { ok: true, message: "Joining as James.", redirectTo: `https://jam-ownstudio.vercel.app/#studio-ticket=${data}` };
}
