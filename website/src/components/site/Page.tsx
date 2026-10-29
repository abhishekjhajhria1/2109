import type { ReactNode } from "react";
import { Nav } from "./Nav";
import { Footer } from "./Footer";

export const SITE_LINKS = [
  { href: "/#how", label: "How it works" },
  { href: "/guide.html", label: "Guide" },
  { href: "/privacy.html", label: "Privacy" },
  { href: "/contact.html", label: "Contact" },
];

/** A plain page of saekhi.com: the nav, a headline, then its own body. */
export function Page({ eyebrow, title, lede, children }: { eyebrow: string; title: ReactNode; lede?: ReactNode; children: ReactNode }) {
  return (
    <>
      <Nav links={SITE_LINKS} cta={{ href: "/#join", label: "Join the beta" }} />
      <main id="main">
        <section className="grain relative overflow-hidden pb-12 pt-32 md:pb-16 md:pt-40">
          <div aria-hidden="true" className="absolute inset-0 -z-10 bg-aurora opacity-70" />
          <div className="container">
            <p className="eyebrow">{eyebrow}</p>
            <h1 className="mt-4 max-w-4xl text-5xl font-extrabold leading-[0.98] tracking-[-0.028em] md:text-7xl">{title}</h1>
            {lede && <div className="lede mt-6 max-w-2xl">{lede}</div>}
          </div>
        </section>
        {children}
      </main>
      <Footer />
    </>
  );
}

/** A long page with its contents beside it on wide screens. */
export function Prose({ toc, html }: { toc: [string, string][]; html: string }) {
  return (
    <section className="pb-24">
      <div className="container grid gap-12 lg:grid-cols-[240px_1fr] lg:gap-20">
        <nav aria-label="On this page" className="hidden lg:block">
          <ul className="sticky top-24 space-y-2.5 border-l pl-5 text-sm">
            {toc.map(([id, label]) => (
              <li key={id}>
                <a href={`#${id}`} className="text-muted-foreground transition-colors hover:text-foreground">
                  {label}
                </a>
              </li>
            ))}
          </ul>
        </nav>
        <div className="prose-page max-w-2xl text-lg [&>h2:first-child]:mt-0" dangerouslySetInnerHTML={{ __html: html }} />
      </div>
    </section>
  );
}
