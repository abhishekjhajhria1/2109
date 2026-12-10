import { Mark } from "./Logo";

export type Source = { id: string; text: string; href: string; site: string };

const SAEKHI = [
  { href: "/guide", label: "Everything it does" },
  { href: "/work", label: "For engineers and managers" },
  { href: "/#join", label: "Join the waitlist" },
];
const COMPANY = [
  { href: "/contact", label: "Contact" },
  { href: "/privacy", label: "Privacy" },
  { href: "mailto:hello@saekhi.com", label: "hello@saekhi.com" },
];

/** The painting the page lifts off at the end (scripts/scenery.mjs): always morning, a butler carrying the day. */
const SCENE = "/assets/scenery/morning-butler";
export const SCENE_LINE = "Tomorrow morning, taken care of.";
export const SCENE_ALT =
  "A painting of a sunny morning by a lake: a student reads under a tree, someone paints by the water, a runner passes, two friends talk on a bench, and a butler crosses the lawn with the day's things on a tray.";

/**
 * One site, one foot. Since 10 Dec 2026 (dec-site-mix) it ends on a painting
 * a screen tall - the owner's "when users have scrolled all the way down then
 * we can show a bg that is too a piece of art", "always morning and
 * cheerful", with a butler taking care of everything. First the old foot, on
 * sunk paper: the S and the wordmark, the line and the small print, two short
 * columns of links (Saekhi and Company), and the sources of a page that has
 * them. It never links to the investor note. Then the painting.
 *
 * The painting sticks to the bottom of the screen inside the foot (index.css),
 * so the paper slides up off it and the page ends on the whole picture. It is
 * only ever on screen at the very end, so the browser's own lazy loading
 * fetches it there, and it can never be the page's first big paint.
 *
 * `base` goes in front of each root-relative link: the investor note passes
 * "https://saekhi.com", because on investors.saekhi.com "/" is the note
 * itself and "/#join" would never reach the waitlist. The pictures are under
 * /assets/, which both hosts serve.
 */
export function Footer({ sources, base = "" }: { sources?: Source[]; base?: string }) {
  const to = (href: string) => (href.startsWith("/") ? base + href : href);
  return (
    <footer className="foot">
      <div className="paper">
        <div className="container">
          <div className="cols">
            <div>
              <a className="wordmark" href={to("/")} aria-label="Saekhi, home">
                <Mark />
                Saekhi
              </a>
              <p>A personal assistant on your phone. It takes care of the day, so your head can do the work.</p>
              <small>&copy; 2026 Saekhi &middot; Made in India</small>
            </div>
            {(
              [
                ["Saekhi", SAEKHI],
                ["Company", COMPANY],
              ] as const
            ).map(([title, links]) => (
              <nav key={title} aria-label={title}>
                <h3>{title}</h3>
                {links.map((l) => (
                  <a key={l.href} href={to(l.href)}>
                    {l.label}
                  </a>
                ))}
              </nav>
            ))}
          </div>

          {sources && sources.length > 0 && (
            <details className="mt-14 border-t border-border pt-6">
              <summary className="cursor-pointer text-sm font-semibold text-muted-foreground hover:text-foreground">Sources</summary>
              <ol className="mt-4 list-decimal space-y-2 pl-5 text-sm text-muted-foreground">
                {sources.map((s) => (
                  // Numbered by its id, so a page that lists only Source 8 shows it as 8, as its link says.
                  <li key={s.id} id={s.id} value={Number(s.id.slice(1)) || undefined}>
                    {s.text}{" "}
                    <a
                      href={s.href}
                      className="font-medium text-foreground underline decoration-foreground/35 decoration-1 underline-offset-4 hover:decoration-foreground"
                      rel="noopener"
                    >
                      {s.site}
                    </a>
                  </li>
                ))}
              </ol>
            </details>
          )}
        </div>
      </div>
      <div className="scene">
        <picture className="view">
          <source type="image/avif" media="(orientation: portrait)" srcSet={`${SCENE}-tall.avif`} />
          <source type="image/webp" media="(orientation: portrait)" srcSet={`${SCENE}-tall.webp`} />
          <source type="image/avif" srcSet={`${SCENE}-wide.avif 1600w, ${SCENE}-wide-2400.avif 2400w`} sizes="100vw" />
          <img
            srcSet={`${SCENE}-wide.webp 1600w, ${SCENE}-wide-2400.webp 2400w`}
            sizes="100vw"
            src={`${SCENE}-wide.webp`}
            alt={SCENE_ALT}
            width={1600}
            height={1000}
            loading="lazy"
            decoding="async"
          />
        </picture>
        <p className="caption">{SCENE_LINE}</p>
      </div>
    </footer>
  );
}
