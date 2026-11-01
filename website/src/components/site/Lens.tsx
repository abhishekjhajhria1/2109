import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { cn } from "@/lib/utils";

// useLayoutEffect warns on the server; the lens only measures in a browser.
const useIsoLayout = typeof window === "undefined" ? useEffect : useLayoutEffect;

/**
 * A pane of glass that slides under the chosen option of a group - a tab, a
 * toggle - the way iOS 26 moves its selection (the owner, 1 Nov 2026: "Add
 * glass elements and animations involving glass elements"). It moves like a
 * drop: the edge it travels toward leaves first and the other edge catches up,
 * so it stretches as it goes and settles with a little give.
 *
 * Put it first inside a `relative` group; mark each option `data-lens-item`
 * and give options `relative z-10` so their words sit on the glass.
 *
 * It measures its own parent, never a ref the group passes in: React attaches
 * a parent's ref after its children's effects have run, so on the first
 * render a passed-in ref was still empty and the lens stayed missing until
 * the first tap (seen 1 Nov 2026).
 */
export function Lens({ index, className }: { index: number; className?: string }) {
  const self = useRef<HTMLSpanElement>(null);
  const [box, setBox] = useState<{ l: number; r: number; t: number; h: number; dir: number } | null>(null);
  const prev = useRef(index);

  useIsoLayout(() => {
    const el = self.current?.parentElement;
    if (!el) return;
    const measure = (dir: number) => {
      // A group in a section the browser is skipping (content-visibility) is
      // left alone: reading its size would make the browser lay the whole
      // section out just to answer (three of these were 60-70 ms tasks each
      // on a throttled load, 1 Nov 2026). The observer below measures it as
      // it nears the screen, by when the browser has drawn it.
      if (el.checkVisibility && !el.checkVisibility({ contentVisibilityAuto: true } as CheckVisibilityOptions)) return;
      const it = el.querySelectorAll<HTMLElement>("[data-lens-item]")[index];
      if (!it || !it.offsetWidth) return;
      const next = { l: it.offsetLeft, r: el.clientWidth - it.offsetLeft - it.offsetWidth, t: it.offsetTop, h: it.offsetHeight, dir };
      // The same place again is not a change: no new render for it.
      setBox((b) => (b && b.l === next.l && b.r === next.r && b.t === next.t && b.h === next.h ? b : next));
    };
    // A tap moves the lens at once. The first placement waits for the
    // ResizeObserver's first report, which comes after the browser has laid
    // the page out anyway, rather than forcing a layout in the middle of
    // hydrating the page (1 Nov 2026: three lenses doing that, and
    // re-rendering for every look, showed up as blocking time on load).
    if (index !== prev.current) measure(Math.sign(index - prev.current));
    prev.current = index;
    // Look again when the group changes size, as it nears the screen, and
    // once the fonts are in.
    const ro = new ResizeObserver(() => measure(0));
    ro.observe(el);
    const io = new IntersectionObserver(([e]) => e.isIntersecting && measure(0), { rootMargin: "20% 0px" });
    io.observe(el);
    let live = true;
    document.fonts?.ready.then(() => live && measure(0));
    return () => {
      live = false;
      ro.disconnect();
      io.disconnect();
    };
  }, [index]);

  // The leading edge moves quickly, the trailing one a beat later.
  const fast = "0.32s cubic-bezier(0.3, 1.25, 0.5, 1)";
  const slow = "0.52s cubic-bezier(0.3, 1.2, 0.45, 1)";
  const transition = !box
    ? "none"
    : box.dir > 0
      ? `right ${fast}, left ${slow}, top ${fast}, height ${fast}`
      : box.dir < 0
        ? `left ${fast}, right ${slow}, top ${fast}, height ${fast}`
        : "none";
  return (
    <span
      ref={self}
      aria-hidden="true"
      className={cn("lens-pill pointer-events-none absolute z-0", !box && "hidden", className)}
      style={box ? { left: box.l, right: box.r, top: box.t, height: box.h, transition } : undefined}
    />
  );
}

/**
 * A chip of glass that flies from where something was tapped to where it
 * lands - into the app's Today, in Try it - then is gone. Transform and
 * opacity only, on the compositor; skipped for reduced motion, and when the
 * place it would land is off the screen.
 */
export function flyGlass(from: Element | DOMRect | null, to: Element | null, label: string) {
  if (!from || !to || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const a = from instanceof Element ? from.getBoundingClientRect() : from;
  const b = to.getBoundingClientRect();
  if (b.bottom < 0 || b.top > innerHeight || a.bottom < 0 || a.top > innerHeight) return;
  const chip = document.createElement("div");
  chip.className = "fly-chip";
  chip.textContent = label;
  document.body.appendChild(chip);
  const w = chip.offsetWidth;
  const h = chip.offsetHeight;
  const x0 = a.left + a.width / 2 - w / 2;
  const y0 = a.top + a.height / 2 - h / 2;
  const x1 = b.left + 18;
  const y1 = b.top + b.height / 2 - h / 2;
  chip.style.left = `${x0}px`;
  chip.style.top = `${y0}px`;
  const dx = x1 - x0;
  const dy = y1 - y0;
  const lift = Math.min(90, Math.abs(dx) * 0.25 + 30);
  const run = chip.animate(
    [
      { transform: "translate3d(0,0,0) scale(0.9)", opacity: 0 },
      { transform: "translate3d(0,0,0) scale(1.04)", opacity: 1, offset: 0.12 },
      { transform: `translate3d(${dx * 0.5}px, ${dy * 0.5 - lift}px, 0) scale(1.06)`, opacity: 1, offset: 0.5 },
      { transform: `translate3d(${dx}px, ${dy}px, 0) scale(0.86)`, opacity: 0.9, offset: 0.9 },
      { transform: `translate3d(${dx}px, ${dy}px, 0) scale(0.8)`, opacity: 0 },
    ],
    { duration: 820, easing: "cubic-bezier(0.45, 0, 0.25, 1)" },
  );
  run.onfinish = () => chip.remove();
  run.oncancel = () => chip.remove();
}
