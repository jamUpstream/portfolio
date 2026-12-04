import { Header } from "@/components/site";
import { SiteMotion } from "@/components/site-motion";
import "../site.css";

export default function SiteLayout({ children }: { children: React.ReactNode }) {
  return <SiteMotion><a href="#main" className="skip-link">Skip to content</a><Header />{children}</SiteMotion>;
}
