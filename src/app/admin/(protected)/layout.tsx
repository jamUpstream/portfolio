import { redirect } from "next/navigation";
import { AdminWorkspace } from "@/components/admin/navigation";
import { administrator } from "@/lib/supabase/server";

export const dynamic = "force-dynamic";

export default async function ProtectedLayout({ children }: { children: React.ReactNode }) {
  if (!await administrator()) redirect("/admin/login");
  return <AdminWorkspace>{children}</AdminWorkspace>;
}
