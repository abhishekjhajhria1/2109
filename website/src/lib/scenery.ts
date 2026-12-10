/**
 * The windows onto the painted lake (Window.tsx; dec-site-mix; the scenery is
 * drawn by scripts/scenery.mjs). One way for every page: the home calls it
 * from src/entries/home.ts, every other page from src/entries/boot.ts.
 *
 * While a window is within half a screen of being seen it gets .live, and its
 * picture fills the screen behind the page, cut to the tile by the tile's
 * clip-path, so the scene holds still as the tile moves over it. Further away
 * it goes back to a still crop, so no more than a couple of screen-sized
 * pictures exist at once. With less motion asked for, windows stay still
 * crops. The browser loads the pictures lazily itself, so without this script
 * a window is a still crop too. The painting in the foot needs no script at
 * all (Footer.tsx).
 */

const reduced = () => matchMedia("(prefers-reduced-motion: reduce)").matches;

export function startScenery() {
  const wins = [...document.querySelectorAll<HTMLElement>("[data-win]")];
  if (!wins.length || reduced() || !("IntersectionObserver" in window)) return;
  const io = new IntersectionObserver(
    (entries) => {
      for (const e of entries) e.target.classList.toggle("live", e.isIntersecting);
    },
    { rootMargin: "50% 0px" },
  );
  for (const w of wins) io.observe(w);
}
