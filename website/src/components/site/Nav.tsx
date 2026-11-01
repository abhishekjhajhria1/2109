import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { Logo } from "./Logo";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

export type NavLink = { href: string; label: string };

// useLayoutEffect warns on the server; the nav only measures in a browser.
const useIsoLayout = typeof window === "undefined" ? useEffect : useLayoutEffect;

/**
 * The nav is a pill of liquid glass floating over the page (1 Nov 2026, the
 * owner: "glass morphism and liquid glass elements"). It is the one place the
 * glass is at its strongest, because it is the one thing always over the
 * content - Apple's rule, in the glass-and-depth skill. On a desktop Chromium
 * it also bends the page at its rim (the lens below); everywhere else it is
 * frosted glass. A pill slides under the section you are in.
 */
export function Nav({ links, cta }: { links: NavLink[]; cta?: { href: string; label: string } }) {
  const [scrolled, setScrolled] = useState(false);
  const [active, setActive] = useState<string | null>(null);
  const list = useRef<HTMLUListElement>(null);
  const bar = useRef<HTMLElement>(null);
  const [pill, setPill] = useState<{ l: number; r: number; dir: number } | null>(null);
  const [slim, setSlim] = useState(false);

  // Reading down the page, the bar draws in to a slimmer pill; the moment you
  // scroll back up, it springs out again (iOS 26's bar does the same).
  useEffect(() => {
    let frame = 0;
    let last = window.scrollY;
    const on = () => {
      if (frame) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        const y = window.scrollY;
        setScrolled(y > 24);
        if (Math.abs(y - last) > 8) {
          setSlim(y > last && y > 480);
          last = y;
        }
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

  useIsoLayout(() => {
    const a = active && list.current?.querySelector<HTMLAnchorElement>(`a[href="${active}"]`);
    if (!a || !list.current) return setPill(null);
    const box = list.current.getBoundingClientRect();
    const r = a.getBoundingClientRect();
    const l = r.left - box.left - 14;
    setPill((p) => ({ l, r: box.width - (r.right - box.left) - 14, dir: p ? Math.sign(l - p.l) : 0 }));
  }, [active]);

  // The lens is drawn for the nav's own size, and redrawn when it changes.
  useEffect(() => {
    const el = bar.current;
    if (!el || !document.documentElement.classList.contains("lens-on")) return;
    // Redrawn once the bar has settled, not on every frame of its morph.
    let t = 0;
    const ro = new ResizeObserver(() => {
      window.clearTimeout(t);
      t = window.setTimeout(() => lens(el.offsetWidth, el.offsetHeight), 160);
    });
    ro.observe(el);
    return () => {
      ro.disconnect();
      window.clearTimeout(t);
    };
  }, []);

  return (
    <header data-nav="" className="fixed inset-x-0 top-0 z-50 px-3 pt-3 md:px-6 md:pt-4">
      <a href="#main" className="sr-only focus:not-sr-only focus:absolute focus:left-4 focus:top-4">
        Skip to content
      </a>
      <nav
        ref={bar}
        aria-label="Main"
        className={cn(
          "liquid lens mx-auto flex items-center justify-between gap-4 rounded-full pl-4 pr-2 md:pl-5",
          slim ? "h-12 max-w-[min(100%,820px)]" : "h-14 max-w-[1180px]",
          // Clearer over the sunrise at the top; more frosted once text runs under it.
          !scrolled && "[--glass-fill:linear-gradient(180deg,rgb(255_255_255/0.42),rgb(255_255_255/0.18))]",
        )}
      >
        <Logo write />
        <ul ref={list} className="relative hidden items-center gap-7 text-[0.92rem] text-muted-foreground lg:flex">
          {/* The section you are in, under a lens that stretches as it moves (as Lens.tsx does). */}
          <li
            aria-hidden="true"
            className={cn("lens-pill absolute top-1/2 -z-10 h-9 -translate-y-1/2 transition-opacity duration-300", pill ? "opacity-100" : "opacity-0")}
            style={
              pill
                ? {
                    left: pill.l,
                    right: pill.r,
                    transition:
                      pill.dir > 0
                        ? "right 0.32s cubic-bezier(0.3,1.25,0.5,1), left 0.52s cubic-bezier(0.3,1.2,0.45,1), opacity 0.3s"
                        : "left 0.32s cubic-bezier(0.3,1.25,0.5,1), right 0.52s cubic-bezier(0.3,1.2,0.45,1), opacity 0.3s",
                  }
                : undefined
            }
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
        <Button href={cta?.href ?? "/#join"} size="sm">
          {cta?.label ?? "Join the waitlist"}
        </Button>
      </nav>
      <LensFilter />
    </header>
  );
}

/**
 * The lens: an SVG filter the nav's backdrop goes through. A displacement map
 * the nav's own size pushes what is under its rim inwards - most at the very
 * edge, nothing in the middle - so text sliding under the nav bends round its
 * curve, as it would under a real pane. Only boot.ts turns it on, and only
 * where it works and is wanted (lensOk there).
 */
function LensFilter() {
  return (
    <svg aria-hidden="true" width="0" height="0" className="absolute">
      <filter id="saekhi-lens" x="0" y="0" width="100%" height="100%" filterUnits="userSpaceOnUse" colorInterpolationFilters="sRGB">
        <feImage id="saekhi-lens-map" x="0" y="0" width="1" height="1" preserveAspectRatio="none" result="map" />
        <feDisplacementMap in="SourceGraphic" in2="map" scale="38" xChannelSelector="R" yChannelSelector="G" />
      </filter>
    </svg>
  );
}

function lens(w: number, h: number) {
  const img = document.getElementById("saekhi-lens-map");
  const filter = document.getElementById("saekhi-lens");
  if (!img || !filter || !w || !h) return;
  const edge = Math.round(h * 0.3);
  const r = h / 2;
  // Red pushes right where it is bright and left where it is dark; green the
  // same downwards. Bright at the left and top edges, dark at the right and
  // bottom, so every edge reads from further in; flat grey in the middle.
  const map = `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">
<defs>
<linearGradient id="x" x1="0" x2="1"><stop offset="0" stop-color="#f00"/><stop offset="1" stop-color="#000"/></linearGradient>
<linearGradient id="y" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0f0"/><stop offset="1" stop-color="#000"/></linearGradient>
<filter id="b" x="-20%" y="-50%" width="140%" height="200%"><feGaussianBlur stdDeviation="${edge / 2.2}"/></filter>
</defs>
<rect width="${w}" height="${h}" fill="#000"/>
<rect width="${w}" height="${h}" fill="url(#x)"/>
<rect width="${w}" height="${h}" fill="url(#y)" style="mix-blend-mode:screen"/>
<rect x="${edge}" y="${edge}" width="${w - 2 * edge}" height="${h - 2 * edge}" rx="${Math.max(0, r - edge)}" fill="rgb(128,128,128)" filter="url(#b)"/>
</svg>`;
  for (const [k, v] of Object.entries({ width: w, height: h })) {
    img.setAttribute(k, String(v));
    filter.setAttribute(k, String(v));
  }
  img.setAttribute("href", `data:image/svg+xml;utf8,${encodeURIComponent(map)}`);
}
