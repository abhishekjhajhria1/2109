import { createElement, type ComponentType } from "react";
import { createRoot, hydrateRoot } from "react-dom/client";
import Lenis from "lenis";
import "lenis/dist/lenis.css";
import "../index.css";

/** Mount a page: take over the prerendered HTML, or draw it in development. */
export function boot(Page: ComponentType) {
  const start = () => {
    glass();
    const root = document.getElementById("root")!;
    if (root.firstElementChild) hydrateRoot(root, createElement(Page));
    else createRoot(root).render(createElement(Page));
    reveal();
    pauseOffscreen();
    smoothScroll();
  };
  // A page the browser readied in the background (speculation rules) waits
  // until it is actually shown, so nothing plays to an empty room.
  const doc = document as Document & { prerendering?: boolean };
  if (doc.prerendering) document.addEventListener("prerenderingchange", start, { once: true });
  else start();
}

/** Anything marked data-reveal rises in once, the first time it is seen; a .glint pane catches the light once. */
function reveal() {
  const io = new IntersectionObserver(
    (entries) => {
      for (const e of entries) {
        if (!e.isIntersecting) continue;
        e.target.classList.add("in");
        io.unobserve(e.target);
      }
    },
    { rootMargin: "0px 0px -8% 0px", threshold: 0.12 },
  );
  const watch = () => document.querySelectorAll("[data-reveal]:not(.in), .glint:not(.in)").forEach((el) => io.observe(el));
  // Once is enough: every pane is in the prerendered HTML, and hydrating a
  // section keeps the same elements. (Looking again on a timer, as tried on
  // 1 Nov 2026, cost a 100 ms task four seconds in.)
  requestAnimationFrame(watch);
}

/**
 * Anything that loops (the moving strip, a drifting scrap, a pulsing dot)
 * stops while it is off-screen: a phone should spend its frames on what the
 * reader is looking at.
 */
function pauseOffscreen() {
  const io = new IntersectionObserver((entries) => {
    for (const e of entries) e.target.classList.toggle("paused", !e.isIntersecting);
  });
  requestAnimationFrame(() => document.querySelectorAll("[data-loop]").forEach((el) => io.observe(el)));
}

/**
 * A mouse wheel glides instead of stepping. Touch keeps the phone's own
 * scrolling, which is already the smoothest there is, and anyone who has asked
 * for less motion keeps the browser's. Links to a section land below the nav.
 */
function smoothScroll() {
  if (!matchMedia("(pointer: fine)").matches || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  new Lenis({ lerp: 0.1, wheelMultiplier: 1, anchors: { offset: -84 }, autoRaf: true });
}

/**
 * Liquid glass (1 Nov 2026). The nav's lens bends the page under its rim
 * through an SVG filter on what is behind it - which only Chromium runs, and
 * which costs a frame's worth of work while the page scrolls under it - so it
 * is turned on only on a desktop Chromium, for someone who has not asked for
 * less motion or less transparency. Everywhere, a pane of .liquid glass
 * catches the light where the mouse is.
 */
function glass() {
  const ua = (navigator as Navigator & { userAgentData?: { brands?: { brand: string }[] } }).userAgentData;
  const chromium = !!ua?.brands?.some((b) => /Chromium/.test(b.brand));
  const fine = matchMedia("(pointer: fine) and (min-width: 1024px)").matches;
  const calm = matchMedia("(prefers-reduced-motion: reduce), (prefers-reduced-transparency: reduce)").matches;
  if (chromium && fine && !calm) document.documentElement.classList.add("lens-on");
  if (!matchMedia("(pointer: fine)").matches) return;
  let frame = 0;
  let last: PointerEvent | null = null;
  document.addEventListener(
    "pointermove",
    (e) => {
      last = e;
      if (frame) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        const el = (last?.target as Element | null)?.closest?.<HTMLElement>(".liquid");
        if (!el || !last) return;
        const r = el.getBoundingClientRect();
        el.style.setProperty("--lx", `${(((last.clientX - r.left) / r.width) * 100).toFixed(1)}%`);
      });
    },
    { passive: true },
  );
}
