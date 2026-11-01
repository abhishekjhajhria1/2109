import { useEffect, useRef, type CSSProperties, type ReactNode } from "react";
import { cn } from "@/lib/utils";

/*
 * Depth (the owner, 1 Nov 2026: "cool 3d figures and animation"). Two cheap
 * ways to make the page feel like it has room in it, both CSS transforms on
 * the GPU, both only for a mouse, both off for reduced motion:
 *
 * - <Tilt>: a group that turns a few degrees toward the pointer, as if held
 *   in the hand; anything inside marked with a `depth` floats in front of it.
 * - useParallax(): sets --mx and --my (-1 to 1) on an element as the pointer
 *   moves over it, for children that move by their own depth.
 */

const calm = () =>
  typeof window === "undefined" || !matchMedia("(pointer: fine)").matches || matchMedia("(prefers-reduced-motion: reduce)").matches;

function follow(area: HTMLElement, apply: (x: number, y: number) => void) {
  let raf = 0;
  let tx = 0, ty = 0, x = 0, y = 0;
  const step = () => {
    raf = 0;
    x += (tx - x) * 0.1;
    y += (ty - y) * 0.1;
    apply(x, y);
    if (Math.abs(tx - x) > 0.001 || Math.abs(ty - y) > 0.001) raf = requestAnimationFrame(step);
  };
  const kick = () => {
    if (!raf) raf = requestAnimationFrame(step);
  };
  const move = (e: PointerEvent) => {
    const r = area.getBoundingClientRect();
    tx = Math.max(-1, Math.min(1, ((e.clientX - r.left) / r.width - 0.5) * 2));
    ty = Math.max(-1, Math.min(1, ((e.clientY - r.top) / r.height - 0.5) * 2));
    kick();
  };
  const leave = () => {
    tx = 0;
    ty = 0;
    kick();
  };
  area.addEventListener("pointermove", move, { passive: true });
  area.addEventListener("pointerleave", leave);
  return () => {
    cancelAnimationFrame(raf);
    area.removeEventListener("pointermove", move);
    area.removeEventListener("pointerleave", leave);
  };
}

/** Turns toward the pointer while it is over the parent element. */
export function Tilt({ children, className, max = 7 }: { children: ReactNode; className?: string; max?: number }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = ref.current;
    const area = el?.parentElement;
    if (!el || !area || calm()) return;
    // Only where it will be used: a 3D group with will-change is its own
    // layer, and a demo animating inside it is redrawn whole every frame. On
    // a phone that cost frames for nothing (1 Nov 2026), so it stays flat.
    el.style.transformStyle = "preserve-3d";
    el.style.willChange = "transform";
    return follow(area, (x, y) => {
      el.style.transform = `rotateY(${(x * max).toFixed(2)}deg) rotateX(${(-y * max * 0.7).toFixed(2)}deg)`;
    });
  }, [max]);
  return (
    <div ref={ref} className={cn("relative", className)}>
      {children}
    </div>
  );
}

/** Floats in front of (or behind) the <Tilt> it sits in, by `z` pixels. */
export function Layer({ z, children, className, style }: { z: number; children: ReactNode; className?: string; style?: CSSProperties }) {
  return (
    <div className={cn("[transform-style:preserve-3d]", className)} style={{ ...style, transform: `translateZ(${z}px)` }}>
      {children}
    </div>
  );
}

/** --mx and --my on the element, from -1 to 1, as the pointer moves over it. */
export function useParallax<T extends HTMLElement>() {
  const ref = useRef<T>(null);
  useEffect(() => {
    const el = ref.current;
    if (!el || calm()) return;
    return follow(el, (x, y) => {
      el.style.setProperty("--mx", x.toFixed(3));
      el.style.setProperty("--my", y.toFixed(3));
    });
  }, []);
  return ref;
}
