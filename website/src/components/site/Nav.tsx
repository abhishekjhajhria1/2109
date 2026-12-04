import { useEffect, useState } from "react";

export type NavLink = { href: string; label: string };

/**
 * The bar at the top of every page, the same as the home page's (.bar in
 * src/film/film.css): the SAEKHI wordmark, a few quiet links, and one ivory
 * button for the one thing to do. Over the page's still it is a dark shade;
 * once the page has scrolled it turns solid, with the one blur the site
 * allows - the bar is the only thing always over the content. On a page of
 * sections (the investor note) the link to the section in the middle of the
 * screen is lit ivory.
 */
export function Nav({ links, cta }: { links: NavLink[]; cta?: { href: string; label: string } }) {
  const [solid, setSolid] = useState(false);
  const [active, setActive] = useState<string | null>(null);

  useEffect(() => {
    let frame = 0;
    const on = () => {
      if (frame) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        setSolid(window.scrollY > 24);
      });
    };
    on();
    window.addEventListener("scroll", on, { passive: true });
    return () => window.removeEventListener("scroll", on);
  }, []);

  // Which section is in the middle of the screen.
  useEffect(() => {
    if (!links.some((l) => l.href.startsWith("#"))) return;
    const targets = Array.from(document.querySelectorAll("main section[id], main > section"));
    if (!targets.length) return;
    const io = new IntersectionObserver(
      (entries) => {
        for (const e of entries) if (e.isIntersecting) setActive(e.target.id ? `#${e.target.id}` : null);
      },
      { rootMargin: "-45% 0px -50% 0px" },
    );
    targets.forEach((t) => io.observe(t));
    return () => io.disconnect();
  }, [links]);

  const label = cta?.label ?? "Join the waitlist";
  return (
    <>
      <a className="skip" href="#main">
        Skip to content
      </a>
      <header className={solid ? "bar solid" : "bar"} data-nav="">
        <a className="wordmark" href="/" aria-label="Saekhi, home">
          Saekhi
        </a>
        <nav aria-label="Main" className="links">
          {links.map((l) => (
            <a key={l.href} className="how" href={l.href} aria-current={active === l.href ? "location" : undefined}>
              {l.label}
            </a>
          ))}
        </nav>
        <a className="btn" href={cta?.href ?? "/#join"}>
          {label === "Join the waitlist" ? (
            <>
              <span className="long">Join the waitlist</span>
              <span className="short">Join</span>
            </>
          ) : (
            label
          )}
        </a>
      </header>
    </>
  );
}
