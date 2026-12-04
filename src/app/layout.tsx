import type { Metadata } from "next";
import { DM_Mono, Instrument_Sans, Schibsted_Grotesk } from "next/font/google";
import { BackToTop } from "@/components/back-to-top";
import { seedSettings } from "@/lib/seed";
import { siteUrl } from "@/lib/site-url";
import "../../design/tokens.css";
import "./globals.css";

const display = Schibsted_Grotesk({ subsets: ["latin"], weight: ["500", "600", "700"], variable: "--font-display" });
const sans = Instrument_Sans({ subsets: ["latin"], weight: ["400", "500", "600"], variable: "--font-sans" });
const mono = DM_Mono({ subsets: ["latin"], weight: ["400", "500"], variable: "--font-mono" });
const themeScript = `(()=>{let theme;try{theme=localStorage.getItem('theme')}catch{}document.documentElement.dataset.theme=theme==='dark'||(theme!=='light'&&matchMedia('(prefers-color-scheme:dark)').matches)?'dark':'light'})()`;
const homeEntryScript = `(() => {
  if (location.pathname !== '/') return;
  const root = document.documentElement;
  const reload = performance.getEntriesByType('navigation')[0]?.type === 'reload';
  root.dataset.homeEntry = reload ? 'reload' : 'pending';
  if (!reload) setTimeout(() => {
    if (root.dataset.homeEntry === 'pending') root.dataset.homeEntry = 'static';
  }, 3000);
})()`;
const description = "James Tercenio designs and builds mobile and web apps from first sketch to working product.";

export const metadata: Metadata = {
  metadataBase: siteUrl,
  title: { default: seedSettings.browser_title, template: "%s | James Tercenio" },
  description,
  openGraph: { title: seedSettings.browser_title, description, type: "website", url: "/", siteName: "James Tercenio" },
  twitter: { card: "summary_large_image", images: ["/opengraph-image"] },
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" className={`${display.variable} ${sans.variable} ${mono.variable}`} data-scroll-behavior="smooth" suppressHydrationWarning>
      <head>
        {/* Apply the saved theme while parsing the document, before the body renders. */}
        <script id="portfolio-theme" dangerouslySetInnerHTML={{ __html: themeScript }} />
        <script id="portfolio-home-entry" dangerouslySetInnerHTML={{ __html: homeEntryScript }} />
      </head>
      <body>
        <div id="theme-curtain" className="curtain theme-curtain" aria-hidden="true"><span /></div>
        {children}
        <BackToTop />
      </body>
    </html>
  );
}
