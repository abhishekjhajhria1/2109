import type { ReactNode } from "react";
import { EVERYTHING, FAQ } from "@/content/home";
import { pixelSVG, GROUP_PIXEL } from "@/content/pixels";

/**
 * The pages around the home page, in the home page's world (1 Dec 2026, the
 * owner: "the other pages are also super cool just like this landing page").
 * The same bar, the same sky behind every word (the 3D scene, src/cinema/
 * world.js, up in the sky until the footer brings it down to the meadow), the
 * same footer laid out like the owner's reference picture, the same type and
 * the same one material for anything that is a thing (src/cinema/cinema.css,
 * src/cinema/pages.css). These are prerendered to HTML and not hydrated: the
 * little that moves is plain script (src/entries/sky-page.js).
 */

const NAV = [
  { href: "/guide", label: "Guide" },
  { href: "/work", label: "For work" },
  { href: "/contact", label: "Contact" },
];

const LIGHT = (
  <div className="light" role="group" aria-label="Day or night">
    <button type="button" data-light-pick="auto" aria-pressed="true" title="Follow my clock">
      <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="8.5" /><path d="M12 7.5V12l3 2" /></svg>
      <span>Auto</span>
    </button>
    <button type="button" data-light-pick="day" aria-pressed="false" title="Day">
      <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="4" /><path d="M12 2.5v2.2M12 19.3v2.2M2.5 12h2.2M19.3 12h2.2M5.3 5.3l1.6 1.6M17.1 17.1l1.6 1.6M5.3 18.7l1.6-1.6M17.1 6.9l1.6-1.6" /></svg>
      <span>Day</span>
    </button>
    <button type="button" data-light-pick="night" aria-pressed="false" title="Night">
      <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10z" /></svg>
      <span>Night</span>
    </button>
  </div>
);

export function SkyShell({ current, children }: { current?: string; children: ReactNode }) {
  return (
    <>
      <canvas id="world" aria-hidden="true" />
      <div className="veil" id="veil" aria-hidden="true" />
      <header className="bar">
        <div className="w">
          <a className="logo" href="/" aria-label="Saekhi, home">Saekhi</a>
          <div className="tools">
            <nav className="pnav" aria-label="Pages">
              {NAV.map((l) => (
                <a key={l.href} href={l.href} aria-current={current === l.href ? "page" : undefined}>{l.label}</a>
              ))}
            </nav>
            {LIGHT}
            <a className="btn sm" href="/#join">Join</a>
          </div>
        </div>
      </header>
      <main id="main" className="page">{children}</main>
      <footer className="foot" id="foot">
        <div className="w">
          <div className="brand">
            <a className="logo" href="/" aria-label="Saekhi, home">Saekhi</a>
            <p>A personal assistant on your phone. It carries the day, so your head can do the work.</p>
            <small>© 2026 Saekhi. Made in India.</small>
          </div>
          <nav className="cols" aria-label="More">
            <div><h3>Saekhi</h3><a href="/guide">Everything it does</a><a href="/work">For engineers and managers</a><a href="/#join">Join the waitlist</a></div>
            <div><h3>Company</h3><a href="/contact">Contact</a><a href="/privacy">Privacy</a><a href="mailto:hello@saekhi.com">hello@saekhi.com</a></div>
          </nav>
        </div>
      </footer>
    </>
  );
}

/** One of Saekhi's pixel icons (src/content/pixels.ts), its two frames taking turns in CSS. */
export function Px({ name }: { name: string }) {
  return <span className="px" dangerouslySetInnerHTML={{ __html: pixelSVG(name) }} />;
}

/**
 * The page's chapter of the story, in pixels (src/cinema/pixelworld.js): people
 * carrying the day's blocks and Saekhi's eaglet doing the carrying. The same
 * scene is the card that led here from the page before, so in browsers with
 * view transitions it grows into place as the page opens.
 */
export function PageScene({ name, label }: { name: string; label: string }) {
  return (
    <section className="scene-band">
      <div className="w">
        <div className="pixwin big">
          <canvas className="pix" data-pix={name} data-h="52" role="img" aria-label={label} style={{ viewTransitionName: `px-${name}` }} />
        </div>
      </div>
    </section>
  );
}

/** Where the story goes next: the next page's scene, small, as the way there. */
export function NextChapter({ href, title, line, name }: { href: string; title: string; line: string; name?: string }) {
  return (
    <section className="nextch">
      <div className="w">
        <a className="chap-card wide" href={href}>
          {name && (
            <span className="pixwin">
              <canvas className="pix" data-pix={name} data-h="48" data-scale="3" aria-hidden="true" style={{ viewTransitionName: `px-${name}` }} />
            </span>
          )}
          <span className="ct"><span className="cn">Next chapter</span><b>{title}</b><small>{line}</small></span>
        </a>
      </div>
    </section>
  );
}

/** The top of a page: what it is, in one line, and a line under it. */
export function PageHead({ kicker, title, children }: { kicker?: string; title: ReactNode; children?: ReactNode }) {
  return (
    <section className="phead">
      <div className="w">
        {kicker && <p className="kicker">{kicker}</p>}
        <h1>{title}</h1>
        {children && <div className="lead">{children}</div>}
      </div>
    </section>
  );
}

/** A long read with its contents beside it on wide screens; the words are the content files', unchanged. */
export function Prose({ toc, html }: { toc: [string, string][]; html: string }) {
  return (
    <section className="read">
      <div className="w rgrid">
        <nav className="toc" aria-label="On this page">
          <ul>{toc.map(([id, label]) => <li key={id}><a href={`#${id}`}>{label}</a></li>)}</ul>
        </nav>
        <div className="prose cube" dangerouslySetInnerHTML={{ __html: html }} />
      </div>
    </section>
  );
}

/** Every group of what the beta does, every line of it. */
export function Everything() {
  return (
    <section className="all">
      <div className="w">
        {EVERYTHING.map((g) => (
          <article key={g.id} className="grp-full" id={g.id}>
            <div className="gh">
              <Px name={GROUP_PIXEL[g.id] ?? "catch"} />
              <p className="n">{g.items.length}</p>
              <div><h2>{g.title}</h2><p>{g.what}</p></div>
            </div>
            <ul>{g.items.map((t) => <li key={t}>{t}</li>)}</ul>
          </article>
        ))}
      </div>
    </section>
  );
}

/** Every fair question. */
export function Questions() {
  return (
    <section className="faq">
      <div className="w">
        <h2>Fair questions.</h2>
        <div className="qs">
          {FAQ.map((f) => (
            <details key={f.q}><summary>{f.q}</summary><p>{f.a}</p></details>
          ))}
        </div>
      </div>
    </section>
  );
}

/** The close every page ends on, before the footer. */
export function JoinLine({ line, sub }: { line: ReactNode; sub?: ReactNode }) {
  return (
    <section className="close">
      <div className="w">
        <h2>{line}</h2>
        <p>{sub ?? "Free in the beta. Android 13 or newer. No account needed."}</p>
        <div className="acts"><a className="btn" href="/#join">Join the waitlist</a></div>
      </div>
    </section>
  );
}
