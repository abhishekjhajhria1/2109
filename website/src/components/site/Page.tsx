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

/** A page's still from the film, in public/assets/film-2/stills/. Kept only
 *  until /work and the investor note are redrawn: no page should use it once
 *  they are. */
export type Still = "guide" | "work" | "privacy" | "contact" | "model" | "investors";
const STILLS = "/assets/film-2/stills";
const PORTRAIT = "(orientation: portrait) and (max-width: 699px)";
/** @deprecated The film's stills belong to the film, on hold at /film. */
export function StillPicture({ name }: { name: Still }) {
  return (
    <picture aria-hidden="true">
      <source type="image/avif" media={PORTRAIT} srcSet={`${STILLS}/${name}-m.avif`} />
      <source type="image/webp" media={PORTRAIT} srcSet={`${STILLS}/${name}-m.webp`} />
      <source type="image/avif" srcSet={`${STILLS}/${name}-d.avif`} />
      <img src={`${STILLS}/${name}-d.webp`} alt="" width={1600} height={900} decoding="async" />
    </picture>
  );
}

/** A sample day's blocks, in order: each kind's fill, as long as its hours. */
const DAY: [string, number][] = [
  ["peach", 1],
  ["sky", 2],
  ["butter", 0.6],
  ["mint", 1.5],
  ["sky", 1],
  ["rose", 0.8],
  ["mint", 1.2],
  ["butter", 0.9],
];

/**
 * The day's band, the site's one ornament: a sample day's blocks side by
 * side in the app's fills, each as wide as its hours (.dayband in
 * index.css). Hidden from screen readers: it is decoration.
 */
export function DayBand({ className = "" }: { className?: string }) {
  return (
    <div className={`dayband ${className}`} aria-hidden="true">
      {DAY.map(([f, w], n) => (
        <i key={n} style={{ ["--f" as string]: `var(--${f})`, ["--w" as string]: w }} />
      ))}
    </div>
  );
}

/**
 * A plain page of saekhi.com, in the app's own paper: the bar, then a header
 * set in type - the page's label, its sentence, one line and, if it has one,
 * the one thing to do (`action`) - over the day's band, then the page's own
 * body. A page whose body cites a
 * source passes it in `sources`, and the foot lists it. `current` is the
 * page's own address, so its link in the bar reads as the page you are on.
 * `plate` hangs one of the app's screens beside the heading (Plate.tsx).
 */
export function Page({
  eyebrow,
  title,
  lede,
  action,
  current,
  sources,
  plate,
  children,
}: {
  eyebrow: string;
  title: ReactNode;
  lede?: ReactNode;
  action?: ReactNode;
  current?: string;
  sources?: Source[];
  plate?: ReactNode;
  children?: ReactNode;
}) {
  return (
    <>
      <Nav links={SITE_LINKS} cta={{ href: "/#join", label: "Join the waitlist" }} current={current} />
      <main id="main">
        <section className={plate ? "page-head with-plate" : "page-head"}>
          <div className="container">
            <div>
              <p className="kick enter">{eyebrow}</p>
              <h1 className="enter" style={{ ["--i" as string]: 1 }}>
                {title}
              </h1>
              {lede && (
                <div className="lede enter" style={{ ["--i" as string]: 2 }}>
                  {lede}
                </div>
              )}
              {action && (
                <div className="acts enter" style={{ ["--i" as string]: 3 }}>
                  {action}
                </div>
              )}
            </div>
            <DayBand className="enter max-w-[560px]" />
            {plate && <div className="ph-plate">{plate}</div>}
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
 * with room above and below (.after).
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
