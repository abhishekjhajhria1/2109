import { Logo } from "./Logo";

export type Source = { id: string; text: string; href: string; site: string };

const PRODUCT = [
  { href: "/#see", label: "See it work" },
  { href: "/#how", label: "How it works" },
  { href: "/#ai", label: "Inside the AI" },
  { href: "/#join", label: "Join the waitlist" },
];
const MORE = [
  { href: "/work", label: "For engineers and managers" },
  { href: "/guide", label: "Guide" },
  { href: "/privacy", label: "Privacy" },
  { href: "/contact", label: "Contact" },
];

/**
 * The same foot on every page of saekhi.com, in sarvam.ai's manner: the name,
 * a line, two short columns, and the word "Saekhi" set large and fading into
 * the page. It never links to the investor note.
 */
export function Footer({ sources }: { sources?: Source[]; links?: { href: string; label: string }[] }) {
  return (
    <footer className="relative overflow-hidden border-t bg-surface/60">
      <div className="container pt-16">
        <div className="grid gap-12 md:grid-cols-[1.4fr_1fr_1fr]">
          <div className="max-w-sm">
            <Logo />
            <p className="mt-4 leading-relaxed text-muted-foreground">Your AI that turns a goal into a plan, and a plan into progress.</p>
            <a href="mailto:hello@saekhi.com" className="mt-4 inline-block font-medium text-indigo hover:underline">
              hello@saekhi.com
            </a>
          </div>
          {[
            ["Saekhi", PRODUCT],
            ["More", MORE],
          ].map(([title, links]) => (
            <nav key={title as string} aria-label={title as string}>
              <p className="text-[0.72rem] font-medium uppercase tracking-[0.2em] text-muted-foreground">{title as string}</p>
              <ul className="mt-4 space-y-3">
                {(links as typeof PRODUCT).map((l) => (
                  <li key={l.href}>
                    <a href={l.href} className="text-foreground/80 transition-colors hover:text-foreground">
                      {l.label}
                    </a>
                  </li>
                ))}
              </ul>
            </nav>
          ))}
        </div>

        {sources && sources.length > 0 && (
          <details className="group mt-14 border-t pt-6">
            <summary className="cursor-pointer text-sm font-medium text-muted-foreground hover:text-foreground">Sources</summary>
            <ol className="mt-4 list-decimal space-y-2 pl-5 text-sm text-muted-foreground">
              {sources.map((s) => (
                <li key={s.id} id={s.id}>
                  {s.text}{" "}
                  <a href={s.href} className="text-indigo underline decoration-indigo/40 underline-offset-2" rel="noopener">
                    {s.site}
                  </a>
                </li>
              ))}
            </ol>
          </details>
        )}

        <p className="mt-14 flex flex-wrap justify-between gap-4 border-t pt-6 text-sm text-muted-foreground">
          <span>&copy; 2026 Saekhi</span>
          <span>Made in India</span>
        </p>
      </div>
      <p
        aria-hidden="true"
        className="pointer-events-none mt-6 select-none text-center font-display text-[24vw] leading-[0.78] tracking-[-0.05em] bg-[linear-gradient(180deg,hsl(var(--indigo)/0.16),hsl(var(--indigo)/0))] bg-clip-text text-transparent md:text-[19vw]"
      >
        Saekhi
      </p>
    </footer>
  );
}
