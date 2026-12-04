import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { redirect } from "next/navigation";
import { LoginForm } from "@/components/admin/login-form";
import { Arrow } from "@/components/site";
import { ThemeToggle } from "@/components/theme-toggle";
import { supabaseConfig } from "@/lib/supabase/config";
import { administrator } from "@/lib/supabase/server";
import cover from "../../../../docs/readme/cover.webp";
import styles from "./login.module.css";

export const dynamic = "force-dynamic";
export const metadata: Metadata = { title: "Admin sign-in" };

export default async function Login() {
  if (await administrator()) redirect("/admin");
  const configured = Boolean(supabaseConfig());

  return <div className={styles.screen}>
    <header className={styles.header}>
      <span className={styles.brand}>James Tercenio</span>
      <div className={styles.utilities}>
        <Link className={styles.siteLink} href="/" target="_blank" rel="noopener" aria-label="View site in a new tab">
          <span>View site</span><Arrow />
        </Link>
        <ThemeToggle />
      </div>
    </header>
    <main className={styles.layout}>
      <div className={styles.formRegion}>
        <section className={styles.card} aria-labelledby="login-heading">
          <div className={styles.intro}>
            <h1 id="login-heading">Sign in</h1>
            <p>Use your admin account to manage the portfolio.</p>
          </div>
          {configured
            ? <LoginForm />
            : <p className={styles.unavailable}>Connect the portfolio database to enable sign-in.</p>}
        </section>
      </div>
      <div className={styles.visual} aria-hidden="true">
        <Image src={cover} alt="" fill unoptimized loading="eager" />
      </div>
    </main>
  </div>;
}
