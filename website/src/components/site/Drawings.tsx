import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

/**
 * The site's drawings (the owner, 10 Dec 2026: "Pastel planner +3 + some
 * drawings"). Small ink drawings on the pastels, the kind a person doodles in
 * the margin of a planner: a path from a dot to a flag, a sun, a cup of chai,
 * books with a sprout, a paper plane, a phone with a bell, a calendar page
 * ticked, a moon, two speech bubbles, an envelope, a lock, a clock, an empty
 * box. Ink lines are 2.5px whatever the size (vector-effect in index.css), on
 * the five pastels and white, so a drawing sits with the stickers around it.
 *
 * They never move: nothing inside an SVG animates on this site (website/README,
 * traps). They are decoration, so each is aria-hidden; the words beside them
 * say everything. Refused, by the owner's rules and `taste`: robots, brains,
 * sparkles, emoji-like faces.
 */
function Drawing({ box, className, children }: { box: string; className?: string; children: ReactNode }) {
  return (
    <svg
      viewBox={box}
      aria-hidden="true"
      focusable="false"
      className={cn("drawing text-foreground", className)}
      fill="none"
      stroke="currentColor"
      strokeWidth={2.5}
      strokeLinecap="round"
      strokeLinejoin="round"
    >
      {children}
    </svg>
  );
}

type Props = { className?: string };

/** From where you are to where you're going: a dot, a dotted path, a flag. */
export function PathDrawing({ className, vertical }: Props & { vertical?: boolean }) {
  if (vertical)
    return (
      <Drawing box="0 0 120 220" className={className}>
        <circle cx="30" cy="22" r="11" className="fill-pastel-mint" />
        <circle cx="30" cy="22" r="3.5" className="fill-foreground" stroke="none" />
        <path d="M34 36C52 70 98 72 92 112S28 150 46 186" strokeDasharray="1 9" />
        <path d="M52 168V206" />
        <path d="M52 170L82 178L52 188Z" className="fill-pastel-rose" />
      </Drawing>
    );
  return (
    <Drawing box="0 0 320 120" className={className}>
      <circle cx="22" cy="92" r="11" className="fill-pastel-mint" />
      <circle cx="22" cy="92" r="3.5" className="fill-foreground" stroke="none" />
      <path d="M36 88C92 112 104 30 168 48S252 96 284 46" strokeDasharray="1 9" />
      <path d="M292 50V8" />
      <path d="M292 10L318 18L292 27Z" className="fill-pastel-rose" />
    </Drawing>
  );
}

/** The morning: a round sun with short rays. */
export function SunDrawing({ className }: Props) {
  const rays = Array.from({ length: 8 }, (_, i) => {
    const a = (i * Math.PI) / 4;
    const p = (r: number) => `${(60 + Math.cos(a) * r).toFixed(1)} ${(60 + Math.sin(a) * r).toFixed(1)}`;
    return `M${p(36)}L${p(46)}`;
  }).join("");
  return (
    <Drawing box="0 0 120 120" className={className}>
      <circle cx="60" cy="60" r="25" className="fill-pastel-butter" />
      <path d={rays} />
    </Drawing>
  );
}

/** A cup of chai on its saucer, still warm. */
export function ChaiDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 120 120" className={className}>
      <path d="M50 42c-6-7 6-11 0-19M64 42c-6-7 6-11 0-19" />
      <path d="M86 60h5a10 10 0 0 1 0 20h-8" />
      <path d="M28 52h58v16a27 27 0 0 1-27 27h-4a27 27 0 0 1-27-27Z" className="fill-pastel-peach" />
      <path d="M30 64h54" />
      <path d="M16 104h82" />
    </Drawing>
  );
}

/** Three books and a sprout: what you learn, growing. */
export function BooksDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 120 120" className={className}>
      <rect x="14" y="88" width="92" height="18" rx="4" className="fill-pastel-sky" />
      <path d="M26 88v18" />
      <rect x="24" y="70" width="80" height="18" rx="4" className="fill-pastel-rose" />
      <path d="M92 70v18" />
      <rect x="18" y="52" width="84" height="18" rx="4" className="fill-pastel-butter" />
      <path d="M30 52v18" />
      <path d="M60 52V26" />
      <path d="M60 38c-12 0-18-8-16-16 10 0 16 6 16 16Z" className="fill-pastel-mint" />
      <path d="M60 32c10 0 18-6 16-16-10 0-16 6-16 16Z" className="fill-pastel-mint" />
    </Drawing>
  );
}

/** A paper plane, off with a dotted trail. */
export function PlaneDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 140 100" className={className}>
      <path d="M8 88c14 0 24-8 34-20" strokeDasharray="1 8" />
      <path d="M22 50L128 12L90 86L68 60Z" className="fill-surface" />
      <path d="M68 60L128 12" />
      <path d="M68 60L64 80L78 70" className="fill-pastel-sky" />
    </Drawing>
  );
}

/** A phone with a bell on it: a reminder at the right moment. */
export function PhoneBellDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 120 120" className={className}>
      <rect x="30" y="14" width="54" height="94" rx="11" className="fill-surface" />
      <path d="M50 22h14" />
      <rect x="38" y="38" width="38" height="14" rx="5" className="fill-pastel-sky" />
      <rect x="38" y="58" width="38" height="14" rx="5" className="fill-pastel-mint" />
      <path d="M48 96h18" />
      <circle cx="88" cy="32" r="17" className="fill-pastel-butter" />
      <path d="M81 37h14M83 37v-6a5 5 0 0 1 10 0v6M86 41h4" />
    </Drawing>
  );
}

/** A calendar page, ticked. */
export function CalendarDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 120 120" className={className}>
      <rect x="18" y="24" width="84" height="80" rx="11" className="fill-surface" />
      <path d="M18 35a11 11 0 0 1 11-11h62a11 11 0 0 1 11 11v10H18Z" className="fill-pastel-rose" />
      <path d="M40 16v16M80 16v16" />
      <path d="M42 74l12 12 26-28" strokeWidth={3.5} />
    </Drawing>
  );
}

/** The evening: a crescent moon and a small cloud. */
export function MoonDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 120 120" className={className}>
      <path d="M74 18a40 40 0 1 0 28 60 33 33 0 1 1-28-60Z" className="fill-pastel-butter" />
      <path d="M22 98a10 10 0 0 1 10-11 14 14 0 0 1 27 2 9 9 0 0 1 1 18H30a8 8 0 0 1-8-9Z" className="fill-surface" />
      <circle cx="96" cy="26" r="2.5" className="fill-foreground" stroke="none" />
      <circle cx="104" cy="44" r="2" className="fill-foreground" stroke="none" />
    </Drawing>
  );
}

/** Two speech bubbles: what came in from every app. */
export function BubblesDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 130 110" className={className}>
      <path d="M26 14h46a16 16 0 0 1 16 16v14a16 16 0 0 1-16 16H40l-14 12V60a16 16 0 0 1-16-16V30a16 16 0 0 1 16-16Z" className="fill-pastel-sky" />
      <path d="M26 32h40M26 43h24" />
      <path d="M104 50H60a16 16 0 0 0-16 16v12a16 16 0 0 0 16 16h30l14 11V94a16 16 0 0 0 16-16V66a16 16 0 0 0-16-16Z" className="fill-pastel-mint" />
      <path d="M62 67h40M62 78h22" />
    </Drawing>
  );
}

/** An envelope: we write once. */
export function EnvelopeDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 120 100" className={className}>
      <rect x="14" y="20" width="92" height="64" rx="9" className="fill-pastel-butter" />
      <path d="M17 25L60 58L103 25" />
      <path d="M17 80L48 54M103 80L72 54" />
    </Drawing>
  );
}

/** A lock: yours, on your phone. */
export function LockDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 120 120" className={className}>
      <path d="M40 56V40a20 20 0 0 1 40 0v16" />
      <rect x="26" y="54" width="68" height="52" rx="13" className="fill-pastel-mint" />
      <circle cx="60" cy="76" r="6" className="fill-foreground" stroke="none" />
      <path d="M60 80v11" strokeWidth={3.5} />
    </Drawing>
  );
}

/** A clock: the right moment. */
export function ClockDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 120 120" className={className}>
      <circle cx="60" cy="62" r="40" className="fill-pastel-peach" />
      <path d="M60 30v6M60 88v6M28 62h6M86 62h6" />
      <path d="M60 62V42M60 62l14 9" strokeWidth={3} />
      <path d="M38 18l-12 10M82 18l12 10" />
    </Drawing>
  );
}

/** An open box with nothing in it: the page that isn't here. */
export function BoxDrawing({ className }: Props) {
  return (
    <Drawing box="0 0 140 120" className={className}>
      <path d="M30 56L42 40h56l12 16Z" className="fill-surface-2" />
      <path d="M30 56L10 44l18-16 14 12Z" className="fill-pastel-peach" />
      <path d="M110 56l20-12-18-16-14 12Z" className="fill-pastel-peach" />
      <path d="M30 56h80v46a6 6 0 0 1-6 6H36a6 6 0 0 1-6-6Z" className="fill-pastel-peach" />
      <path d="M58 74h24" />
    </Drawing>
  );
}
