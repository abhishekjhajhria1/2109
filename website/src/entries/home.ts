// saekhi.com's home page (src/pages/Home.tsx), since 10 Dec 2026. The page is
// prerendered by React and is NOT hydrated: this script is plain, so a phone
// runs no framework to read it. It marks the strip as the day is read, runs
// the tomorrow box (the real core, loaded on focus), the tabs, the wall's
// buttons on a phone and the waitlist, and wires the windows and the painted morning (src/lib/scenery.ts).
// Without it every word and picture is on the page.
import "../index.css";
import "../pages/home.css";
import { startTomorrow } from "../film/tomorrow.js";
import { startWaitlist } from "../lib/waitlist-form.js";
import { startScenery } from "../lib/scenery";

const $ = <T extends Element = HTMLElement>(s: string, el: ParentNode = document) => el.querySelector<T>(s);
const $$ = <T extends Element = HTMLElement>(s: string, el: ParentNode = document) => [...el.querySelectorAll<T>(s)];

/**
 * The day strip: the chapter crossing the middle of the screen is the one
 * being read. Its link gets aria-current and its square fills; the line under
 * the strip moves to it with a transform. Before the first chapter and after
 * the last, no link is current and the line is gone.
 */
function startStrip() {
  const strip = $("[data-strip]");
  if (!strip || !("IntersectionObserver" in window)) return;
  const links = $$<HTMLAnchorElement>("a", strip);
  const line = $(".now", strip);
  const secs = links.map((a) => document.getElementById(a.hash.slice(1)));
  const seen = new Set<number>();
  let cur = -1;
  const mark = () => {
    const n = seen.size ? Math.max(...seen) : -1;
    if (n === cur) return;
    cur = n;
    links.forEach((a, k) => (k === n ? a.setAttribute("aria-current", "location") : a.removeAttribute("aria-current")));
    strip.classList.toggle("on", n >= 0);
    if (n >= 0 && line) line.style.transform = `translate3d(${n * 100}%, 0, 0)`;
  };
  const io = new IntersectionObserver(
    (entries) => {
      for (const e of entries) {
        const n = secs.indexOf(e.target as HTMLElement);
        if (e.isIntersecting) seen.add(n);
        else seen.delete(n);
      }
      mark();
    },
    { rootMargin: "-45% 0px -50% 0px" },
  );
  for (const s of secs) if (s) io.observe(s);
}

/** Whose day: tabs, by click or by the arrow keys, Home and End. Without this script all three panels show. */
function startTabs() {
  const list = $('[role="tablist"]');
  if (!list) return;
  const tabs = $$<HTMLButtonElement>('[role="tab"]', list);
  const panels = tabs.map((t) => document.getElementById(t.getAttribute("aria-controls") ?? ""));
  const pick = (n: number, focus: boolean) => {
    tabs.forEach((t, k) => {
      t.setAttribute("aria-selected", String(k === n));
      t.tabIndex = k === n ? 0 : -1;
      panels[k]?.toggleAttribute("data-on", k === n);
    });
    if (focus) tabs[n].focus();
  };
  tabs.forEach((t, n) => t.addEventListener("click", () => pick(n, false)));
  list.addEventListener("keydown", (e) => {
    const n = tabs.indexOf(document.activeElement as HTMLButtonElement);
    if (n < 0) return;
    const last = tabs.length - 1;
    const k = { ArrowRight: n === last ? 0 : n + 1, ArrowLeft: n === 0 ? last : n - 1, Home: 0, End: last }[e.key];
    if (k === undefined) return;
    e.preventDefault();
    pick(k, true);
  });
}

/**
 * The wall on a phone (Wall.tsx, home.css): one row that swipes sideways.
 * The buttons and the arrow keys move it a group at a time and the count says
 * which group is in view. Without this the row still swipes and the buttons
 * stay hidden; on a wider screen the wall is not a row and none of it shows.
 */
function startWall() {
  const wall = $("[data-wall]");
  const back = $<HTMLButtonElement>("[data-wall-back]");
  const forward = $<HTMLButtonElement>("[data-wall-forward]");
  const count = $("[data-wall-count]");
  if (!wall || !back || !forward || !count || !("IntersectionObserver" in window)) return;
  const tiles = [...wall.children] as HTMLElement[];
  const phone = matchMedia("(max-width: 639px)");
  const still = matchMedia("(prefers-reduced-motion: reduce)");
  const seen = new Map<Element, number>();
  let at = 0;
  const show = () => {
    count.textContent = `${at + 1} ${count.dataset.of ?? "of"} ${tiles.length}`;
    back.disabled = at === 0;
    forward.disabled = at === tiles.length - 1;
  };
  // The group most in view is the one being read.
  const io = new IntersectionObserver(
    (entries) => {
      for (const e of entries) seen.set(e.target, e.intersectionRatio);
      let best = -1;
      tiles.forEach((t, n) => {
        const r = seen.get(t) ?? 0;
        if (r > best + 0.01) [best, at] = [r, n];
      });
      show();
    },
    { root: wall, threshold: [0, 0.25, 0.5, 0.75, 1] },
  );
  for (const t of tiles) io.observe(t);
  const go = (n: number) => {
    const t = tiles[Math.max(0, Math.min(tiles.length - 1, n))];
    wall.scrollTo({ left: t.offsetLeft - tiles[0].offsetLeft, behavior: still.matches ? "auto" : "smooth" });
  };
  back.addEventListener("click", () => go(at - 1));
  forward.addEventListener("click", () => go(at + 1));
  wall.addEventListener("keydown", (e) => {
    if (!phone.matches) return;
    const n = { ArrowRight: at + 1, ArrowLeft: at - 1, Home: 0, End: tiles.length - 1 }[e.key];
    if (n === undefined) return;
    e.preventDefault();
    go(n);
  });
  // A row that scrolls is a stop for the keyboard, named; a wall is not.
  const fit = () => {
    if (phone.matches) {
      wall.tabIndex = 0;
      wall.setAttribute("role", "region");
      wall.setAttribute("aria-label", wall.dataset.region ?? "");
    } else for (const a of ["tabindex", "role", "aria-label"]) wall.removeAttribute(a);
  };
  phone.addEventListener("change", fit);
  fit();
  show();
}

function start() {
  startStrip();
  startTomorrow($("#try"));
  startTabs();
  startWall();
  startWaitlist($("#wl"));
  startScenery();
}

// A page the browser readied in the background (speculation rules) waits
// until it is actually shown.
const doc = document as Document & { prerendering?: boolean };
const run = async () => {
  // In development the page is not prerendered: draw it first, with React,
  // which only the dev server ever loads.
  const root = document.getElementById("root");
  if (import.meta.env.DEV && root && !root.firstElementChild) {
    const [{ createElement }, { createRoot }, { default: Home }, { flushSync }] = await Promise.all([
      import("react"),
      import("react-dom/client"),
      import("../pages/Home"),
      import("react-dom"),
    ]);
    flushSync(() => createRoot(root).render(createElement(Home)));
  }
  start();
};
if (doc.prerendering) document.addEventListener("prerenderingchange", () => void run(), { once: true });
else void run();
