// saekhi.com's home page (src/pages/Home.tsx), since 10 Dec 2026. The page is
// prerendered by React and is NOT hydrated: this script is plain, so a phone
// runs no framework to read it. It plays the day once, answers the four small
// things to tap, starts the tomorrow field (the real core, loaded on focus)
// and the waitlist. Without it, every word is on the page and the day is
// already planned.
import "../index.css";
import "../pages/home.css";
import { startTomorrow } from "../film/tomorrow.js";
import { startWaitlist } from "../lib/waitlist-form.js";

const $ = <T extends Element = HTMLElement>(s: string, el: ParentNode = document) => el.querySelector<T>(s);
const $$ = <T extends Element = HTMLElement>(s: string, el: ParentNode = document) => [...el.querySelectorAll<T>(s)];
const reduced = () => matchMedia("(prefers-reduced-motion: reduce)").matches;

/**
 * The hero: what came in falls into the day. Each row starts on top of the
 * card it came from (measured, then moved there with a transform) and glides
 * home, one after another; its card then steps back with "In today" on it.
 * Gym came from no card: Saekhi found the hour, so it rises in last. Only
 * transform and opacity move. With less motion asked for, the day is simply
 * finished.
 */
function startDay() {
  const stage = $("#stage");
  if (!stage) return;
  const raws = $$("#stage .raw");
  const rows = $$("#stage .row");
  const replay = $<HTMLButtonElement>("[data-replay]", stage);
  let timers: number[] = [];

  const finish = () => {
    timers.forEach(clearTimeout);
    timers = [];
    stage.classList.remove("pre");
    for (const r of rows) {
      r.style.transform = "";
      r.style.opacity = "";
    }
    for (const c of raws) c.classList.add("caught");
  };

  const play = () => {
    timers.forEach(clearTimeout);
    timers = [];
    if (reduced()) return finish();
    stage.classList.add("pre");
    for (const c of raws) c.classList.remove("caught");
    for (const r of rows) {
      r.style.transform = "none";
      r.style.opacity = "";
    }
    const home = rows.map((r) => r.getBoundingClientRect());
    rows.forEach((r, n) => {
      const from = r.dataset.from;
      if (!from) {
        r.style.transform = "translate3d(0, 12px, 0)";
        r.style.opacity = "0";
        return;
      }
      const card = raws[Number(from)];
      const a = card.getBoundingClientRect();
      const b = home[n];
      const dx = a.left + a.width / 2 - (b.left + b.width / 2);
      const dy = a.top + a.height / 2 - (b.top + b.height / 2);
      const rot = getComputedStyle(card).getPropertyValue("--rot").trim() || "0deg";
      r.style.transform = `translate3d(${dx}px, ${dy}px, 0) rotate(${rot}) scale(0.82)`;
      r.style.opacity = "0";
    });
    document.documentElement.classList.remove("hero-pre");
    void stage.offsetWidth;
    requestAnimationFrame(() =>
      requestAnimationFrame(() => {
        stage.classList.remove("pre");
        rows.forEach((r, n) => {
          timers.push(
            window.setTimeout(() => {
              r.style.transform = "";
              r.style.opacity = "";
              const from = r.dataset.from;
              if (from) raws[Number(from)].classList.add("caught");
            }, 260 + n * 170),
          );
        });
      }),
    );
  };

  if (replay) {
    replay.hidden = reduced();
    replay.addEventListener("click", play);
  }

  // Play once the faces have landed, so nothing is measured in a fallback
  // face and then jumps; and only on a page that is actually shown.
  const go = () => {
    const fonts = document.fonts ? document.fonts.ready : Promise.resolve();
    fonts.then(() => (reduced() ? finish() : play()));
  };
  go();
}

/** The four small things to tap, each a thing the beta does today. */
function startTiles() {
  for (const tile of $$("[data-tile]")) {
    const out = $("p.out", tile);
    // What a tap would say is in the page for a reader without scripts; with
    // them, it is said only once tapped, to the screen reader too.
    if (out) {
      out.dataset.say = out.textContent ?? "";
      out.textContent = "";
    }
    const kind = tile.dataset.tile;
    tile.addEventListener("click", (e) => {
      const b = (e.target as Element).closest<HTMLButtonElement>("button[data-act]");
      if (!b || b.getAttribute("aria-pressed") === "true") return;
      if (kind === "share" && out) {
        b.setAttribute("aria-pressed", "true");
        out.textContent = out.dataset.say ?? "";
      } else if (kind === "ring" && out) {
        const it = $(".it", tile);
        for (const x of $$<HTMLButtonElement>("button", tile)) {
          x.setAttribute("aria-pressed", x === b ? "true" : "false");
          x.disabled = x !== b;
        }
        if (b.dataset.act === "done") {
          it?.classList.add("done");
          out.textContent = out.dataset.done ?? "";
        } else out.textContent = out.dataset.later ?? "";
      } else if (kind === "fit") {
        b.setAttribute("aria-pressed", "true");
        for (const k of $$("[data-now]", tile)) k.textContent = `· ${k.dataset.now}`;
        $(".fit li .it", tile)?.classList.add("gone");
      } else if (kind === "recall" && out) {
        b.setAttribute("aria-pressed", "true");
        out.textContent = out.dataset.say ?? "";
        if (b.dataset.next) b.textContent = b.dataset.next;
      }
    });
  }
}

function start() {
  startDay();
  startTiles();
  startTomorrow($("#try"));
  startWaitlist($("#wl"));
}

// A page the browser readied in the background (speculation rules) waits
// until it is actually shown, so the day does not play to an empty room.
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
