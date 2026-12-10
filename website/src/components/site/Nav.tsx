import { useEffect, useState } from "react";
import { Mark } from "./Logo";

export type NavLink = { href: string; label: string };

/**
 * The bar at the top of every page: the S and the wordmark, a few quiet
 * links, and one ink button for the one thing to do. Since 10 Dec 2026 (the
 * Pastel planner) it is always solid - paper under an ink line - and sticks
 * to the top in the page's flow, so it needs no script to change and
 * nothing is ever hidden under it - except on the home page, where it
 * scrolls away and the day strip sticks instead. On a page of sections (the investor
 * note) the link to the section in the middle of the screen is highlighted;
 * the link to the page you are on always is.
 */
export function Nav({
  links,
  cta,
  current,
  stick = true,
}: {
  links: NavLink[];
  cta?: { href: string; label: string };
  /** The href of the page this bar is on, so its link reads as current. */
  current?: string;
  /** False on the home page, where the day strip under the bar is what stays at the top. */
  stick?: boolean;
}) {
  const [active, setActive] = useState<string | null>(null);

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
  const home = current === "/";
  return (
    <>
      <a className="skip" href="#main">
        Skip to content
      </a>
      <header className={stick ? "bar" : "bar flow"} data-nav="">
        <a className="wordmark" href={home ? "#main" : "/"} aria-label={home ? "Saekhi, back to the top" : "Saekhi, home"}>
          <Mark />
          Saekhi
        </a>
        <nav aria-label="Main" className="links">
          {links.map((l) => (
            <a
              key={l.href}
              className="how"
              href={l.href}
              aria-current={l.href === current ? "page" : active === l.href ? "location" : undefined}
            >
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
