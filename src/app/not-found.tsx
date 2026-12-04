import Link from "next/link";
import styles from "./status.module.css";

export default function NotFound() {
  return <main className={styles.status}>
    <p className={styles.code}>404</p>
    <h1>Page not found.</h1>
    <Link href="/">Back to the portfolio</Link>
  </main>;
}
