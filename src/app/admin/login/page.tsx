import Link from "next/link";
import { redirect } from "next/navigation";
import { ActionForm, Field } from "@/components/admin/form";
import { signIn } from "@/lib/admin/actions";
import { supabaseConfig } from "@/lib/supabase/config";
import { administrator } from "@/lib/supabase/server";
import styles from "../admin.module.css";

export const dynamic = "force-dynamic";

export default async function Login() {
  if (await administrator()) redirect("/admin");
  return <main className={styles.login}>
    <div className={styles.title}><div><h1>Portfolio admin</h1><p>Sign in to edit your portfolio.</p></div></div>
    {supabaseConfig()
      ? <ActionForm action={signIn} submit="Sign in">
        <Field name="email" label="Email" type="email" autoComplete="username" />
        <Field name="password" label="Password" type="password" autoComplete="current-password" />
      </ActionForm>
      : <p className={styles.helper}>The portfolio database must be connected before sign-in is available.</p>}
    <div className={styles.panel}><Link className={styles.button} href="/" target="_blank" rel="noopener">View site</Link></div>
  </main>;
}
