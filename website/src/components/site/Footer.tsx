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
 * One site, one foot: the home page's, word for word (the <footer class="foot">
 * in index.html, .foot in src/film/film.css). The wordmark, the line and the
 * small print, then two short columns of links under small capitals - Saekhi
 * and Company - on the black ground under a hairline. Every page opens on a
 * still from the film, so the small print says the people in it are
 * illustrations, as the home page's does; a page without a still would pass
 * `illustrated={false}` and drop that sentence. A page with sources lists
 * them under it. It never links to the investor note. The film's grain, one
 * still tile over the whole page, comes with it, as it does on the home page.
 * Every page has the same foot. `base` goes in front of each root-relative
 * link: the investor note passes "https://saekhi.com", because on
 * investors.saekhi.com "/" is the note itself and "/#join" would never reach
 * the waitlist.
 */
export function Footer({
  sources,
  illustrated = true,
  base = "",
}: {
  sources?: Source[];
  illustrated?: boolean;
  base?: string;
}) {
  const to = (href: string) => (href.startsWith("/") ? base + href : href);
  return (
    <>
      <footer className="foot">
        <div className="container">
          <div className="cols">
            <div>
              <a className="wordmark" href={to("/")} aria-label="Saekhi, home">
                Saekhi
              </a>
              <p>A personal assistant on your phone. It takes care of the day, so your head can do the work.</p>
              <small>
                {illustrated && "The people in the film are illustrations. "}&copy; 2026 Saekhi &middot; Made in India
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
            <details className="mt-14 border-t pt-6">
              <summary className="cursor-pointer text-sm text-faint transition-colors hover:text-foreground">Sources</summary>
              <ol className="mt-4 list-decimal space-y-2 pl-5 text-sm text-faint">
                {sources.map((s) => (
                  // Numbered by its id, so a page that lists only Source 8 shows it as 8, as its link says.
                  <li key={s.id} id={s.id} value={Number(s.id.slice(1)) || undefined}>
                    {s.text}{" "}
                    <a
                      href={s.href}
                      className="text-muted-foreground underline decoration-gold/50 underline-offset-4 transition-colors hover:text-foreground hover:decoration-gold"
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
      <div className="grain" aria-hidden="true" />
    </>
  );
}
