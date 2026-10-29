import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { Logo } from "./Logo";
import { Button } from "@/components/ui/button";
import { BETA_MAIL, cn } from "@/lib/utils";

export type NavLink = { href: string; label: string };

// useLayoutEffect warns on the server; the nav only measures in a browser.
const useIsoLayout = typeof window === "undefined" ? useEffect : useLayoutEffect;

/**
 * The nav steps aside while you read down the page and comes back the moment
 * you scroll up. A hairline shows how far through the page you are, and a pill
 * slides under the section you are in.
 */
export function Nav({ links, cta }: { links: NavLink[]; cta?: { href: string; label: string } }) {
  const [scrolled, setScrolled] = useState(false);
  const [hidden, setHidden] = useState(false);
  const [active, setActive] = useState<string | null>(null);
  const bar = useRef<HTMLDivElement>(null);
  const list = useRef<HTMLUListElement>(null);
  const [pill, setPill] = useState<{ x: number; w: number } | null>(null);

  useEffect(() => {
    let last = window.scrollY;
    let frame = 0;
    const on = () => {
      if (frame) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        const y = window.scrollY;
        const max = document.documentElement.scrollHeight - window.innerHeight;
        bar.current?.style.setProperty("transform", `scaleX(${max > 0 ? Math.min(1, y / max) : 0})`);
        setScrolled(y > 12);
        if (Math.abs(y - last) > 6) {
          setHidden(y > last && y > 160);
          last = y;
        }
      });
    };
    on();
    window.addEventListener("scroll", on, { passive: true });
    return () => window.removeEventListener("scroll", on);
  }, []);

  // Which section is in the middle of the screen. Every section is watched,
  // so the pill leaves when you are in one the nav does not name.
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

  useIsoLayout(() => {
    const a = active && list.current?.querySelector<HTMLAnchorElement>(`a[href="${active}"]`);
    if (!a || !list.current) return setPill(null);
    const box = list.current.getBoundingClientRect();
    const r = a.getBoundingClientRect();
    setPill({ x: r.left - box.left - 12, w: r.width + 24 });
  }, [active]);

  return (
    <header
      data-nav=""
      className={cn(
        "fixed inset-x-0 top-0 z-50 transition-[transform,background-color,box-shadow] duration-500 ease-[cubic-bezier(0.22,1,0.36,1)]",
        scrolled ? "bg-background shadow-[0_1px_0_0_hsl(var(--border))]" : "bg-transparent",
        hidden && "-translate-y-full",
      )}
      onFocus={() => setHidden(false)}
    >
      <a href="#main" className="sr-only focus:not-sr-only focus:absolute focus:left-4 focus:top-4">
        Skip to content
      </a>
      <nav className="container flex h-16 items-center justify-between gap-4" aria-label="Main">
        <Logo write />
        <ul ref={list} className="relative hidden items-center gap-8 text-sm text-muted-foreground md:flex">
          <li
            aria-hidden="true"
            className={cn(
              "absolute top-1/2 -z-10 h-8 -translate-y-1/2 rounded-full bg-surface-2 transition-all duration-500 ease-[cubic-bezier(0.22,1,0.36,1)]",
              pill ? "opacity-100" : "opacity-0",
            )}
            style={pill ? { left: pill.x, width: pill.w } : undefined}
          />
          {links.map((l) => (
            <li key={l.href}>
              <a
                href={l.href}
                aria-current={active === l.href ? "location" : undefined}
                className={cn("transition-colors duration-300 hover:text-foreground", active === l.href && "text-foreground")}
              >
                {l.label}
              </a>
            </li>
          ))}
        </ul>
        <Button href={cta?.href ?? BETA_MAIL} size="sm">
          {cta?.label ?? "Join the beta"}
        </Button>
      </nav>
      <div aria-hidden="true" className="absolute inset-x-0 bottom-0 h-[2px] overflow-hidden">
        <div ref={bar} className="h-full origin-left bg-primary will-change-transform" style={{ transform: "scaleX(0)" }} />
      </div>
    </header>
  );
}
