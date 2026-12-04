import Link from "next/link";
import styles from "../admin.module.css";

export default function AdminDashboard() {
  return <>
    <div className={styles.title}><h1>Portfolio dashboard</h1></div>
    <ul className={styles.list}>
      <li className={styles.row}><div><h2>Projects</h2><p>Publish work and manage screenshots.</p></div><Link className={styles.button} href="/admin/projects">Manage projects</Link></li>
      <li className={styles.row}><div><h2>Site content</h2><p>Edit the homepage and contact details.</p></div><Link className={styles.button} href="/admin/content">Edit content</Link></li>
      <li className={styles.row}>
        <div><h2>Profile</h2><p>Update skills and experience.</p></div>
        <div className={styles.actions}>
          <Link className={styles.button} href="/admin/profile/skills">Skills</Link>
          <Link className={styles.button} href="/admin/profile/experience">Experience</Link>
        </div>
      </li>
    </ul>
  </>;
}
