import { createElement, type ComponentType } from "react";
import { createRoot, hydrateRoot } from "react-dom/client";
import "../index.css";

/**
 * Mount a page: take over the prerendered HTML, or draw it in development.
 * Since 10 Dec 2026 the page scrolls as the browser scrolls it: the wheel's
 * glide (Lenis) asked for a frame sixty times a second for as long as a page
 * was open, and the rise-in on scroll hid every section until a script ran.
 * Both are gone (website/README.md, "Feel").
 */
export function boot(Page: ComponentType) {
  const start = () => {
    const root = document.getElementById("root")!;
    if (root.firstElementChild) hydrateRoot(root, createElement(Page));
    else createRoot(root).render(createElement(Page));
    pauseOffscreen();
    linksIntoDetails();
  };
  // A page the browser readied in the background (speculation rules) waits
  // until it is actually shown, so nothing plays to an empty room.
  const doc = document as Document & { prerendering?: boolean };
  if (doc.prerendering) document.addEventListener("prerenderingchange", start, { once: true });
  else start();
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
 * A link to a line inside a <details> - a note's "Source 8" pointing into the
 * Sources at the foot - opens the list at once and brings the line to the
 * middle of the screen. Left to the browser, the list opened but the page
 * stayed put: it scrolled while the list still had no height, since a list
 * grows open (details::details-content in index.css). The same happens when
 * a page is opened at #s8, or its address changes to it.
 */
function linksIntoDetails() {
  let flight = 0;

  /** Scroll the line to the middle, and keep aiming at it until it holds still. */
  const bring = (target: Element) => {
    const mine = ++flight;
    const behavior: ScrollBehavior = matchMedia("(prefers-reduced-motion: reduce)").matches ? "instant" : "smooth";
    const aim = () => target.scrollIntoView({ block: "center", behavior });
    const where = () => target.getBoundingClientRect().top + window.scrollY;
    // A section below the first screen is laid out only as it comes near
    // (.lazy-section), so one the page passes on the way can grow and move
    // the line. The reader's own scroll ends the chase.
    const done = new AbortController();
    const stop = () => done.abort();
    for (const type of ["wheel", "touchstart", "keydown", "pointerdown"]) {
      window.addEventListener(type, stop, { passive: true, signal: done.signal });
    }
    let at = where();
    let y = window.scrollY;
    let calm = 0;
    let frames = 0;
    const follow = () => {
      if (done.signal.aborted || mine !== flight || ++frames > 300) return stop();
      const now = where();
      if (Math.abs(now - at) > 1) {
        at = now;
        calm = 0;
        aim();
      } else if (window.scrollY === y) {
        if (++calm > 12) return stop();
      } else {
        calm = 0;
      }
      y = window.scrollY;
      requestAnimationFrame(follow);
    };
    aim();
    requestAnimationFrame(follow);
  };

  const land = (hash: string) => {
    let id = "";
    try {
      id = decodeURIComponent(hash.slice(1));
    } catch {
      return false;
    }
    const target = id ? document.getElementById(id) : null;
    const details = target?.closest("details");
    if (!target || !details) return false;
    // Open without the grow, so the line has its place before the page moves.
    details.classList.add("at-once");
    details.open = true;
    requestAnimationFrame(() => {
      bring(target);
      requestAnimationFrame(() => details.classList.remove("at-once"));
    });
    return true;
  };

  document.addEventListener("click", (e) => {
    if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
    const a = e.target instanceof Element ? e.target.closest("a[href^='#']") : null;
    const hash = a?.getAttribute("href");
    if (!hash || !land(hash)) return;
    e.preventDefault();
    if (location.hash !== hash) history.pushState(null, "", hash);
  });
  window.addEventListener("hashchange", () => land(location.hash));

  // Opened at #s8: once the page is drawn and its type has loaded.
  if (!location.hash) return;
  const hash = location.hash;
  let tries = 0;
  const attempt = () => {
    if (location.hash === hash && !land(hash) && ++tries < 60) requestAnimationFrame(attempt);
  };
  (document.fonts?.ready ?? Promise.resolve()).then(() => requestAnimationFrame(attempt));
}
