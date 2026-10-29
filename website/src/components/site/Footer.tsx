import { Logo } from "./Logo";

export type Source = { id: string; text: string; href: string; site: string };

const LINKS = [
  { href: "/guide.html", label: "Guide" },
  { href: "/privacy.html", label: "Privacy" },
  { href: "/contact.html", label: "Contact" },
];

/** The same foot on every page of saekhi.com. It never links to the investor note. */
export function Footer({ sources, links = LINKS }: { sources?: Source[]; links?: { href: string; label: string }[] }) {
  return (
    <footer className="border-t bg-surface/40">
      <div className="container py-14">
        <div className="flex flex-col gap-10 md:flex-row md:items-start md:justify-between">
          <div className="max-w-sm">
            <Logo />
            <p className="mt-4 text-muted-foreground">The personal assistant that turns chaos into a plan.</p>
            <a href="mailto:hello@saekhi.com" className="mt-4 inline-block font-semibold text-primary-bright hover:underline">
              hello@saekhi.com
            </a>
          </div>
          <nav aria-label="Footer">
            <ul className="flex gap-8 text-sm">
              {links.map((l) => (
                <li key={l.href}>
                  <a href={l.href} className="text-muted-foreground transition-colors hover:text-foreground">
                    {l.label}
                  </a>
                </li>
              ))}
            </ul>
          </nav>
        </div>

        {sources && sources.length > 0 && (
          <details className="group mt-12 rounded-xl border px-5 py-4 open:bg-surface" open>
            <summary className="cursor-pointer text-sm font-semibold text-muted-foreground">Sources</summary>
            <ol className="mt-4 list-decimal space-y-2 pl-5 text-sm text-muted-foreground">
              {sources.map((s) => (
                <li key={s.id} id={s.id}>
                  {s.text}{" "}
                  <a href={s.href} className="text-primary-bright underline decoration-primary-bright/40 underline-offset-2" rel="noopener">
                    {s.site}
                  </a>
                </li>
              ))}
            </ol>
          </details>
        )}

        <div className="hairline mt-12" />
        <p className="mt-6 flex flex-wrap justify-between gap-4 text-sm text-muted-foreground">
          <span>&copy; 2026 Saekhi</span>
          <span>Made in India</span>
        </p>
      </div>
    </footer>
  );
}
