import type { ReactNode } from "react";
import { Nav } from "./Nav";
import { Footer } from "./Footer";
import { Ornament, Sunrise } from "./Sunrise";

export const SITE_LINKS = [
  { href: "/#see", label: "See it work" },
  { href: "/#ai", label: "Inside the AI" },
  { href: "/work", label: "For work" },
  { href: "/guide", label: "Guide" },
  { href: "/privacy", label: "Privacy" },
  { href: "/contact", label: "Contact" },
];

/** A plain page of saekhi.com: the nav, a headline, then its own body. */
export function Page({ eyebrow, title, lede, children }: { eyebrow: string; title: ReactNode; lede?: ReactNode; children: ReactNode }) {
  return (
    <>
      <Nav links={SITE_LINKS} cta={{ href: "/#join", label: "Join the waitlist" }} />
      <main id="main">
        <section className="relative isolate overflow-hidden pb-14 pt-36 text-center md:pb-20 md:pt-44">
          <Sunrise />
          <div className="container">
            <Ornament className="mx-auto text-indigo/60" />
            <p className="eyebrow mt-5">{eyebrow}</p>
            <h1 className="mx-auto mt-5 max-w-4xl text-[2.9rem] leading-[1.02] tracking-[-0.03em] [font-weight:370] md:text-[4.5rem]">{title}</h1>
            {lede && <div className="lede mx-auto mt-6 max-w-2xl">{lede}</div>}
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
          <ul className="sticky top-28 space-y-2.5 border-l pl-5 text-sm">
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
