"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState, type ReactNode } from "react";
import { signOut } from "@/lib/admin/actions";
import styles from "@/app/admin/admin.module.css";
import { ThemeToggle } from "@/components/theme-toggle";
import { ActionForm } from "./form";
import { AdminDialog } from "./dialog";

const links = [
  { href: "/admin", label: "Dashboard", icon: "dashboard" },
  { href: "/admin/projects", label: "Projects", icon: "folder" },
  { href: "/admin/content", label: "Content", icon: "document" },
] as const;
const profileLinks = [
  { href: "/admin/profile/skills", label: "Skills", icon: "code" },
  { href: "/admin/profile/experience", label: "Experience", icon: "briefcase" },
] as const;

const iconPaths = {
  dashboard: "M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z",
  folder: "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z",
  document: "M6 3h8l4 4v14H6z M14 3v5h4 M9 12h6 M9 16h6",
  profile: "M16 8a4 4 0 1 1-8 0 4 4 0 0 1 8 0z M4 21v-2a5 5 0 0 1 5-5h6a5 5 0 0 1 5 5v2",
  code: "m8 6-6 6 6 6 m8-12 6 6-6 6 m-3-15-2 18",
  briefcase: "M5 7h14a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2z M8 7V5a1 1 0 0 1 1-1h6a1 1 0 0 1 1 1v2 M3 12a22 22 0 0 0 18 0 M12 12v3",
  globe: "M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0z M3 12h18 M12 3a15 15 0 0 0 0 18 M12 3a15 15 0 0 1 0 18",
  menu: "M4 6h16M4 12h16M4 18h16",
  close: "M6 6l12 12M18 6 6 18",
  moon: "M20.9 13.5A9 9 0 0 1 10.5 3.1a9 9 0 1 0 10.4 10.4z",
  sun: "M16 12a4 4 0 1 1-8 0 4 4 0 0 1 8 0z M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.4 1.4m11.2 11.2L19 19M5 19l1.4-1.4M17.6 6.4 19 5",
  signOut: "M10 17l5-5-5-5m5 5H3m9-8h7a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-7",
};

function NavIcon({ name }: { name: keyof typeof iconPaths }) {
  return <svg className={styles.navIcon} aria-hidden="true" width="18" height="18" viewBox="0 0 24 24"
    fill="none" stroke="currentColor" strokeWidth="1.65" strokeLinecap="round" strokeLinejoin="round">
    <path d={iconPaths[name]} />
  </svg>;
}

export function AdminWorkspace({ children }: { children: ReactNode }) {
  const pathname = usePathname();
  const mobileMenu = useRef<HTMLDialogElement>(null);
  const [menuOpen, setMenuOpen] = useState(false);
  const [profileToggle, setProfileToggle] = useState<{ path: string; open: boolean } | null>(null);
  const onProfile = pathname.startsWith("/admin/profile/");
  const profileOpen = profileToggle?.path === pathname ? profileToggle.open : onProfile;
  const closeMenu = () => mobileMenu.current?.close();

  useEffect(() => {
    mobileMenu.current?.close();
  }, [pathname]);

  useEffect(() => {
    const desktop = matchMedia("(min-width: 960px)");
    function closeOnDesktop() {
      if (desktop.matches) mobileMenu.current?.close();
    }
    desktop.addEventListener("change", closeOnDesktop);
    return () => desktop.removeEventListener("change", closeOnDesktop);
  }, []);

  function sidebarContent(profileId: string, mobile = false) {
    return <>
      <div className={styles.sidebarHeading}>
        <Link href="/admin" className={styles.sidebarBrand} onNavigate={closeMenu}>Admin</Link>
        {mobile && <button type="button" className={styles.button} aria-label="Close" onClick={closeMenu}>
          <NavIcon name="close" />
        </button>}
      </div>
      <div className={styles.sidebarMenu}>
        <nav aria-label="Portfolio administration">
          <ul className={styles.navigationList}>
            {links.map(({ href, label, icon }) => {
              const current = pathname === href;
              const active = current || (href !== "/admin" && pathname.startsWith(`${href}/`));
              return <li key={href}>
                <Link href={href} className={styles.navItem} data-active={active}
                  aria-current={current ? "page" : undefined} onNavigate={closeMenu}><NavIcon name={icon} />{label}</Link>
              </li>;
            })}
            <li>
              <button type="button" className={styles.navItem} data-active={onProfile && !profileOpen}
                aria-expanded={profileOpen} aria-controls={profileId}
                onClick={() => setProfileToggle({ path: pathname, open: !profileOpen })}>
                <NavIcon name="profile" />Profile <span className={styles.chevron} aria-hidden="true" />
              </button>
              <div id={profileId} className={styles.profileDisclosure} data-open={profileOpen} inert={!profileOpen}>
                <div className={styles.profileClip}>
                  <ul className={styles.profileLinks}>
                    {profileLinks.map(({ href, label, icon }) => <li key={href}>
                      <Link href={href} className={styles.navItem} data-active={pathname === href}
                        aria-current={pathname === href ? "page" : undefined} onNavigate={closeMenu}><NavIcon name={icon} />{label}</Link>
                    </li>)}
                  </ul>
                </div>
              </div>
            </li>
          </ul>
        </nav>
        <div className={styles.sidebarActions}>
          <Link href="/" className={styles.navItem} target="_blank" rel="noopener"><NavIcon name="globe" />View site</Link>
        </div>
      </div>
    </>;
  }

  return <div className={styles.workspace}>
    <a href="#admin-content" className="skip-link">Skip to admin content</a>
    <header className={styles.header}>
      <button type="button" className={`${styles.button} ${styles.menuToggle}`} aria-label="Menu" aria-expanded={menuOpen}
        aria-haspopup="dialog" aria-controls="admin-mobile-sidebar" onClick={() => {
          mobileMenu.current?.showModal();
          setMenuOpen(true);
        }}>
        <NavIcon name="menu" />
      </button>
      <div className={`${styles.actions} ${styles.headerActions}`}>
        <ThemeToggle className={`${styles.button} ${styles.headerTheme}`}>
          <span className={styles.headerLabel}>Dark mode</span>
          <span className={`${styles.headerIcon} ${styles.headerMoon}`}><NavIcon name="moon" /></span>
          <span className={`${styles.headerIcon} ${styles.headerSun}`}><NavIcon name="sun" /></span>
        </ThemeToggle>
        <AdminDialog label="Sign out" title="Sign out of the CMS?" destructive triggerContent={<>
          <span className={styles.headerLabel}>Sign out</span>
          <span className={styles.headerIcon}><NavIcon name="signOut" /></span>
        </>}>
          <ActionForm action={signOut} submit="Sign out">
            <p>You’ll need to sign in again to edit your portfolio.</p>
          </ActionForm>
        </AdminDialog>
      </div>
    </header>
    <aside className={styles.sidebar}>{sidebarContent("admin-profile-links")}</aside>
    <dialog id="admin-mobile-sidebar" ref={mobileMenu} className={styles.mobileSidebar} aria-label="CMS menu"
      onClose={() => setMenuOpen(Boolean(mobileMenu.current?.open))}
      onClick={event => {
        if (event.target === event.currentTarget) closeMenu();
      }}>
      <div className={styles.mobileSidebarContent}>{sidebarContent("admin-mobile-profile-links", true)}</div>
    </dialog>
    <main id="admin-content" className={styles.content} tabIndex={-1}>{children}</main>
  </div>;
}
