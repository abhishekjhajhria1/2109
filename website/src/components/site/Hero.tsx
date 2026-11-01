import { useEffect, useState } from "react";
import { Button } from "@/components/ui/button";
import { Ornament, Sunrise } from "./Sunrise";
import { cn } from "@/lib/utils";
import { SHOW_FROM, formatCount, useWaitlistCount } from "@/lib/waitlist";

/**
 * The first screen, in the manner of sarvam.ai (the owner, 1 Nov 2026): the
 * headline centred over a sunrise, a fine ornament above it, two pill
 * buttons, and the proof under it. The student's own problem still comes
 * first, one line at a time (the owner, 30 Oct 2026, chose "Problem line
 * above headline").
 *
 * The headline is the line the owner liked best on the page - "From where
 * you are to where you're going" (1 Nov 2026: "keep it ... Maybe we can use
 * similar version in top section too", then "Think of something cool or
 * other ways to include it"). The road under "where you are" is dotted; the
 * one under "where you're going" draws itself in. The line it replaced stays
 * just under it, to say what Saekhi is.
 *
 * Right under it, in place of a 3D sun the owner turned down, the app itself
 * to play with (Try.tsx, Playground.tsx): "interacting elements of mobile
 * app".
 */
const PAINS = [
  "Placements next month, and nothing planned?",
  "An exam, a job hunt and twelve WhatsApp groups?",
  "Starting “from Monday”, for the third Monday?",
  "Studied it last week, and it's already gone?",
  "Want to be a data analyst, but where to start?",
  "The lab record is due tomorrow? Since when?",
];

function Pains() {
  const [at, setAt] = useState(0);
  useEffect(() => {
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const t = window.setInterval(() => setAt((n) => (n + 1) % PAINS.length), 3400);
    return () => window.clearInterval(t);
  }, []);
  return (
    <div className="enter mx-auto w-full max-w-[30rem]" style={{ ["--i" as string]: 1 }}>
      <div className="h-px bg-[linear-gradient(90deg,transparent,hsl(var(--indigo)/0.35),transparent)]" />
      <p className="py-2.5 text-[0.95rem] text-indigo sm:text-base">
        <span className="sr-only">{PAINS[0]}</span>
        <span aria-hidden="true" className="grid">
          {PAINS.map((p, k) => (
            <span
              key={p}
              className={cn(
                "[grid-area:1/1] transition-[opacity,transform,filter] duration-700 ease-out",
                k === at ? "translate-y-0 opacity-100 blur-0" : "pointer-events-none translate-y-1.5 opacity-0 blur-[2px]",
              )}
            >
              {p}
            </span>
          ))}
        </span>
      </p>
      <div className="h-px bg-[linear-gradient(90deg,transparent,hsl(var(--indigo)/0.35),transparent)]" />
    </div>
  );
}

/** The real count, once there is enough of it to be worth saying (lib/waitlist.ts). */
export function WaitlistCount({ className }: { className?: string }) {
  const n = useWaitlistCount();
  const shown = n !== null && n >= SHOW_FROM;
  return (
    <p className={cn("text-balance text-sm text-muted-foreground", className)} aria-live="polite">
      <span className="relative mr-2.5 inline-flex h-2 w-2 align-middle" aria-hidden="true">
        <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-live/60 motion-reduce:animate-none" />
        <span className="relative inline-flex h-2 w-2 rounded-full bg-live" />
      </span>
      {shown ? (
        <span>
          <b className="font-semibold tabular-nums text-foreground">{formatCount(n)}</b> on the waitlist for the Play Store and
          App Store
        </span>
      ) : (
        <span>Free Android beta today · Play Store and App Store next</span>
      )}
    </p>
  );
}

const LINE_1 = ["From", "where", "you", "are"];
const LINE_2 = ["to", "where", "you're", "going."];

export function Hero() {
  const [drawn, setDrawn] = useState(false);
  useEffect(() => {
    const t = window.setTimeout(() => setDrawn(true), 900);
    return () => window.clearTimeout(t);
  }, []);
  return (
    <section data-loop="" className="relative isolate overflow-hidden pb-10 pt-32 md:pt-40" aria-labelledby="hero-title">
      <Sunrise />

      <div className="container relative text-center">
        <Ornament className="enter mx-auto text-indigo/60" />
        <div className="mt-5">
          <Pains />
        </div>

        <h1 id="hero-title" className="mx-auto mt-7 text-[2.55rem] leading-[1.04] tracking-[-0.03em] [font-weight:360] min-[400px]:text-[2.8rem] sm:text-[4.4rem] lg:text-[5.4rem]">
          <span className="block">
            {LINE_1.map((w, i) => (
              <span key={i}>
                <span className={cn("enter enter-word", i > 0 && "road-here")} style={{ ["--i" as string]: i + 2 }}>
                  {w}
                </span>{" "}
              </span>
            ))}
          </span>
          <span className="block">
            {LINE_2.map((w, i) => (
              <span key={i}>
                <span
                  className={cn("enter enter-word", i > 0 && `accent-word road-there${drawn ? " in" : ""}`)}
                  style={{ ["--i" as string]: i + 6 }}
                >
                  {w}
                </span>
                {i < LINE_2.length - 1 ? " " : ""}
              </span>
            ))}
          </span>
        </h1>

        <p className="enter mx-auto mt-7 max-w-[34rem] font-display text-[1.45rem] leading-snug text-foreground/80 sm:text-[1.7rem]" style={{ ["--i" as string]: 10 }}>
          Your AI that turns a goal into a plan, and a plan into progress.
        </p>
        <p className="enter lede mx-auto mt-3 max-w-[34rem] !text-lg" style={{ ["--i" as string]: 11 }}>
          Pick an exam, a job or a skill. Saekhi lays out the road, fits today's step into your real day, and keeps you going.
        </p>

        <div className="enter mt-9 flex flex-wrap items-center justify-center gap-3" style={{ ["--i" as string]: 12 }}>
          <Button href="#join" size="lg" arrow className="max-sm:w-full">
            Join the waitlist
          </Button>
          <Button href="#try" variant="ghost" size="lg" className="max-sm:w-full">
            Try it here
          </Button>
        </div>
        <div className="enter mt-7" style={{ ["--i" as string]: 13 }}>
          <WaitlistCount />
        </div>

      </div>
    </section>
  );
}
