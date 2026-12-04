export type Source = { id: string; text: string; href: string; site: string };

const PRODUCT = [
  { href: "/", label: "Home" },
  { href: "/#join", label: "Join the waitlist" },
];
const MORE = [
  { href: "/work", label: "For engineers and managers" },
  { href: "/guide", label: "Guide" },
  { href: "/privacy", label: "Privacy" },
  { href: "/contact", label: "Contact" },
];

/**
 * The same foot on every page of saekhi.com, the home page's (.foot in
 * src/film/film.css): the wordmark and a line, then two short columns of
 * links under small capitals, on the black ground under a hairline. A page
 * with sources lists them under it. It never links to the investor note.
 * The film's grain, one still tile over the whole page, comes with it, as it
 * does on the home page.
 */
export function Footer({ sources }: { sources?: Source[]; links?: { href: string; label: string }[] }) {
  return (
    <>
      <footer className="foot">
        <div className="container">
          <div className="cols">
            <div>
              <a className="wordmark" href="/" aria-label="Saekhi, home">
                Saekhi
              </a>
              <p>Your AI that turns a goal into a plan, and a plan into progress.</p>
              <a href="mailto:hello@saekhi.com" className="mail mt-3 inline-block">
                hello@saekhi.com
              </a>
              <small>&copy; 2026 Saekhi &middot; Made in India</small>
            </div>
            {[
              ["Saekhi", PRODUCT],
              ["More", MORE],
            ].map(([title, links]) => (
              <nav key={title as string} aria-label={title as string}>
                <h3>{title as string}</h3>
                {(links as typeof PRODUCT).map((l) => (
                  <a key={l.href} href={l.href}>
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
                  <li key={s.id} id={s.id}>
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
