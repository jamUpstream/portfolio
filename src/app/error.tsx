"use client";

import Link from "next/link";
import styles from "./status.module.css";

export default function ErrorPage({ retry }: { error: Error; retry: () => void }) {
  return <main className={styles.status}>
    <h1>This page couldn’t load.</h1>
    <div className={styles.actions}><button onClick={retry}>Try again</button><Link href="/">Back to the portfolio</Link></div>
  </main>;
}
