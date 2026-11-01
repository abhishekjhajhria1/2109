import type { CSSProperties, ReactNode } from "react";
import { cn } from "@/lib/utils";

/*
 * The notebook kit (30 Oct 2026, the owner chose "Student notebook"): what a
 * student adds to a printed page - a pen's underline, a circle, an arrow, a
 * tick, a sticky note, a strip of tape. Used sparingly, as notes on the page,
 * never for body text. A scribble draws itself when its block comes into view
 * (index.css, .scribble); with reduced motion it is simply there.
 */

const PATHS = {
  underline: { box: "0 0 200 22", d: ["M4 13 C 52 6, 122 4, 196 9", "M34 18 C 84 14, 142 14, 182 16"] },
  circle: {
    box: "0 0 200 84",
    d: ["M104 8 C 44 5, 8 22, 9 44 C 10 66, 62 79, 112 77 C 166 75, 196 59, 193 38 C 190 17, 150 6, 88 12"],
  },
  arrow: { box: "0 0 100 64", d: ["M5 10 C 34 2, 64 14, 80 44", "M67 41 L 81 46 L 85 31"] },
  "arrow-down": { box: "0 0 60 90", d: ["M30 4 C 14 28, 44 52, 28 82", "M18 70 L 28 84 L 40 72"] },
  check: { box: "0 0 24 24", d: ["M4 13.5 L 9.5 19 L 20 5.5"] },
  star: { box: "0 0 40 40", d: ["M20 4 L 24 16 L 36 17 L 26 25 L 30 37 L 20 30 L 10 37 L 14 25 L 4 17 L 16 16 Z"] },
} as const;

export function Scribble({
  kind,
  className,
  width = 3,
  delay,
}: {
  kind: keyof typeof PATHS;
  className?: string;
  width?: number;
  /** When the pen starts, after its block comes into view. */
  delay?: number;
}) {
  const p = PATHS[kind];
  return (
    <svg
      viewBox={p.box}
      aria-hidden="true"
      className={cn("scribble overflow-visible", className)}
      fill="none"
      stroke="currentColor"
      strokeWidth={width}
      strokeLinecap="round"
      strokeLinejoin="round"
      style={delay === undefined ? undefined : ({ "--draw": `${delay}ms` } as CSSProperties)}
    >
      {p.d.map((d) => (
        <path key={d} d={d} pathLength={1} />
      ))}
    </svg>
  );
}

/** A note in the margin, in the student's hand. */
export function Hand({ children, className, tone = "blue" }: { children: ReactNode; className?: string; tone?: "blue" | "red" | "pencil" }) {
  return (
    <span
      className={cn(
        "font-hand leading-tight",
        tone === "blue" && "text-primary-bright",
        tone === "red" && "text-redpen",
        tone === "pencil" && "text-pencil",
        className,
      )}
    >
      {children}
    </span>
  );
}

/** A strip of tape holding something to the page. */
export function Tape({ className }: { className?: string }) {
  return (
    <span
      aria-hidden="true"
      className={cn("absolute z-20 block h-6 w-20 bg-tape/80 shadow-[0_1px_2px_rgb(0_0_0/0.08)]", className)}
      style={{ clipPath: "polygon(3% 8%, 97% 0, 100% 50%, 96% 100%, 2% 94%, 0 48%)" }}
    />
  );
}

/** A sticky note, a little crooked. */
export function Sticky({ children, className, tilt = -2 }: { children: ReactNode; className?: string; tilt?: number }) {
  return (
    <div
      className={cn("relative bg-sticky p-5 text-ink shadow-[0_10px_18px_-12px_rgb(0_0_0/0.45)]", className)}
      style={{ transform: `rotate(${tilt}deg)` }}
    >
      {children}
    </div>
  );
}

/** A ticked line on a to-do list. */
export function Ticked({ children, className, state = "live" }: { children: ReactNode; className?: string; state?: "live" | "building" }) {
  return (
    <li className={cn("flex gap-3 leading-snug", className)}>
      <span
        aria-hidden="true"
        className={cn(
          "mt-0.5 grid h-5 w-5 shrink-0 place-items-center rounded-[4px] border-2",
          state === "live" ? "border-foreground/70 text-live" : "border-coming/70 text-coming",
        )}
      >
        {state === "live" ? (
          <svg viewBox="0 0 24 24" className="h-4 w-4 -translate-y-0.5 translate-x-0.5" fill="none" stroke="currentColor" strokeWidth={3.4} strokeLinecap="round" strokeLinejoin="round">
            <path d="M4 13.5 9.5 19 21 4" />
          </svg>
        ) : (
          <span className="h-1.5 w-1.5 rounded-full bg-coming" />
        )}
      </span>
      <span>{children}</span>
    </li>
  );
}
