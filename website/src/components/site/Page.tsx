import type { ReactNode } from "react";
import { Nav } from "./Nav";
import { Footer, type Source } from "./Footer";

export const SITE_LINKS = [
  { href: "/", label: "Home" },
  { href: "/work", label: "For work" },
  { href: "/guide", label: "Guide" },
  { href: "/privacy", label: "Privacy" },
  { href: "/contact", label: "Contact" },
];

/** A page's still from the film, in public/assets/film-2/stills/: NAME-d (1600x900) and NAME-m (506x900, portrait phones). */
export type Still = "guide" | "work" | "privacy" | "contact" | "model" | "investors";

const STILLS = "/assets/film-2/stills";
// Portrait phones get the tall cut; everything else the wide one. The same
// query as the home page's <picture> and each page's preload in its <head>.
const PORTRAIT = "(orientation: portrait) and (max-width: 699px)";

/**
 * A still from the film, full bleed, under a dark shade so the words read. The
 * picture is decoration (the words say everything), so it has no alt text,
 * and the header is black underneath it, so a still that is not there yet
 * still looks right.
 */
export function StillPicture({ name }: { name: Still }) {
  return (
    <picture aria-hidden="true">
      <source type="image/avif" media={PORTRAIT} srcSet={`${STILLS}/${name}-m.avif`} />
      <source type="image/webp" media={PORTRAIT} srcSet={`${STILLS}/${name}-m.webp`} />
      <source type="image/avif" srcSet={`${STILLS}/${name}-d.avif`} />
      {/* fetchpriority in lower case: React 18 passes it through as written. */}
      <img src={`${STILLS}/${name}-d.webp`} alt="" width={1600} height={900} decoding="async" {...{ fetchpriority: "high" }} />
    </picture>
  );
}

/**
 * A plain page of saekhi.com: the bar, a still from the film with the page's
 * label, headline and one line over it at the bottom left (as the home
 * page's stills set theirs) and, if the page has one, the one thing to do
 * under the line (`action`), then the page's own body, if it has one. A page
 * whose body cites a source passes it in `sources`, and the foot lists it.
 */
export function Page({
  eyebrow,
  title,
  lede,
  action,
  still,
  sources,
  children,
}: {
  eyebrow: string;
  title: ReactNode;
  lede?: ReactNode;
  action?: ReactNode;
  still: Still;
  sources?: Source[];
  children?: ReactNode;
}) {
  return (
    <>
      <Nav links={SITE_LINKS} cta={{ href: "/#join", label: "Join the waitlist" }} />
      <main id="main">
        <section className="page-still">
          <StillPicture name={still} />
          <div className="shade" aria-hidden="true" />
          <div className="words">
            <p className="kick">{eyebrow}</p>
            <h1>{title}</h1>
            {lede && <div className="lede">{lede}</div>}
            {action && <div className="acts">{action}</div>}
          </div>
        </section>
        {children}
      </main>
      <Footer sources={sources} />
    </>
  );
}

/**
 * A long page with its contents beside it on wide screens, under a hairline
 * with the home page's room above and below (.after).
 */
export function Prose({ toc, html }: { toc: [string, string][]; html: string }) {
  return (
    <section className="after">
      <div className="container grid gap-12 lg:grid-cols-[240px_1fr] lg:gap-20">
        <nav aria-label="On this page" className="hidden lg:block">
          <ul className="toc sticky top-28">
            {toc.map(([id, label]) => (
              <li key={id}>
                <a href={`#${id}`}>{label}</a>
              </li>
            ))}
          </ul>
        </nav>
        <div className="prose-page max-w-2xl text-[1.0625rem]" dangerouslySetInnerHTML={{ __html: html }} />
      </div>
    </section>
  );
}
