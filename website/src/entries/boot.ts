import { createElement, type ComponentType } from "react";
import { createRoot, hydrateRoot } from "react-dom/client";
import Lenis from "lenis";
import "lenis/dist/lenis.css";
import "../index.css";

/** Mount a page: take over the prerendered HTML, or draw it in development. */
export function boot(Page: ComponentType) {
  const start = () => {
    const root = document.getElementById("root")!;
    if (root.firstElementChild) hydrateRoot(root, createElement(Page));
    else createRoot(root).render(createElement(Page));
    reveal();
    pauseOffscreen();
    smoothScroll();
    spotlight();
  };
  // A page the browser readied in the background (speculation rules) waits
  // until it is actually shown, so nothing plays to an empty room.
  const doc = document as Document & { prerendering?: boolean };
  if (doc.prerendering) document.addEventListener("prerenderingchange", start, { once: true });
  else start();
}

/** Anything marked data-reveal rises in once, the first time it is seen. */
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
  const watch = () => document.querySelectorAll("[data-reveal]:not(.in)").forEach((el) => io.observe(el));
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

/** A soft light follows the pointer across a card, on screens with a mouse. */
function spotlight() {
  if (!matchMedia("(hover: hover) and (pointer: fine)").matches) return;
  let card: HTMLElement | null = null;
  document.addEventListener(
    "pointermove",
    (e) => {
      const next = (e.target as Element | null)?.closest?.(".card") as HTMLElement | null;
      if (next !== card) {
        card?.classList.remove("lit");
        card = next;
        card?.classList.add("lit");
      }
      if (!card) return;
      const r = card.getBoundingClientRect();
      card.style.setProperty("--mx", `${e.clientX - r.left}px`);
      card.style.setProperty("--my", `${e.clientY - r.top}px`);
    },
    { passive: true },
  );
}
