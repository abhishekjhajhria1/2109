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

/**
 * One site, one foot: the S and the wordmark, the line and the small print,
 * then two short columns of links - Saekhi and Company - on the pressed-in
 * paper under an ink line. A page with sources lists them under it. It never
 * links to the investor note. `base` goes in front of each root-relative
 * link: the investor note passes "https://saekhi.com", because on
 * investors.saekhi.com "/" is the note itself and "/#join" would never reach
 * the waitlist.
 */
export function Footer({ sources, base = "" }: { sources?: Source[]; base?: string }) {
  const to = (href: string) => (href.startsWith("/") ? base + href : href);
  return (
    <footer className="foot">
        <div className="container">
          <div className="cols">
            <div>
              <a className="wordmark" href={to("/")} aria-label="Saekhi, home">
                <Mark />
                Saekhi
              </a>
              <p>A personal assistant on your phone. It takes care of the day, so your head can do the work.</p>
              <small>
                &copy; 2026 Saekhi &middot; Made in India
              </small>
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
            <details className="mt-14 border-t-2 border-dashed border-border pt-6">
              <summary className="cursor-pointer text-sm font-semibold text-muted-foreground transition-colors hover:text-foreground">Sources</summary>
              <ol className="mt-4 list-decimal space-y-2 pl-5 text-sm text-muted-foreground">
                {sources.map((s) => (
                  // Numbered by its id, so a page that lists only Source 8 shows it as 8, as its link says.
                  <li key={s.id} id={s.id} value={Number(s.id.slice(1)) || undefined}>
                    {s.text}{" "}
                    <a
                      href={s.href}
                      className="font-medium text-foreground underline decoration-foreground/35 decoration-2 underline-offset-4 transition-colors hover:decoration-foreground"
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
    </footer>
  );
}
