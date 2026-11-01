import { useCallback, useEffect, useState } from "react";
import { Button } from "@/components/ui/button";
import { Scribble } from "./Notebook";
import { GoalToPlan } from "./GoalToPlan";
import { cn } from "@/lib/utils";
import { EVERYTHING_COUNT } from "@/content/home";

/**
 * The student's own problem, one line at a time, above the promise (the
 * owner, 30 Oct 2026: "can't this site be made in such a way that users
 * understand and relates to ps in first glance"). Written in red pen at the
 * top of the page, the way you'd scribble a worry in a notebook. Each is one
 * Saekhi answers today. Every line sits in the same grid cell, so a change
 * never moves the page; a screen reader hears the first, and reduced motion
 * keeps it.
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
    const t = window.setInterval(() => setAt((n) => (n + 1) % PAINS.length), 3200);
    return () => window.clearInterval(t);
  }, []);
  return (
    <p className="enter font-hand text-2xl leading-snug text-redpen sm:text-[1.75rem]" style={{ ["--i" as string]: 0 }}>
      <span className="sr-only">{PAINS[0]}</span>
      <span aria-hidden="true" className="grid">
        {PAINS.map((p, k) => (
          <span
            key={p}
            className={cn(
              "[grid-area:1/1] transition-[opacity,transform] duration-500 ease-out",
              k === at ? "translate-y-0 -rotate-1 opacity-100" : "pointer-events-none translate-y-2 -rotate-1 opacity-0",
            )}
          >
            {p}
          </span>
        ))}
      </span>
    </p>
  );
}

const HEAD: [string, boolean?][] = [
  ["Your"], ["AI"], ["that"], ["turns"], ["a"], ["goal", true], ["into"], ["a"], ["plan,"], ["and"], ["a"], ["plan"], ["into"],
];

export function Hero() {
  const [planned, setPlanned] = useState(false);
  const [lit, setLit] = useState(false);
  const onDone = useCallback((done: boolean) => setPlanned(done), []);
  // The highlighter goes over "goal" once the headline has arrived.
  useEffect(() => {
    const t = window.setTimeout(() => setLit(true), 900);
    return () => window.clearTimeout(t);
  }, []);
  return (
    <section className="relative pb-16 pt-28 md:pb-24 md:pt-36">
      <div className="container grid items-center gap-x-6 gap-y-12 lg:grid-cols-[1.05fr_1fr]">
        <div className="relative z-20 max-w-[640px]">
          <Pains />

          <h1 className="mt-5 text-[2.5rem] font-extrabold leading-[1.06] sm:text-[3.5rem] lg:text-[4.1rem]">
            {HEAD.map(([w, mark], i) => (
              <span key={i}>
                <span className="enter enter-word" style={{ ["--i" as string]: i + 1 }}>
                  {/* Not cn(): tailwind-merge reads accent-* as one utility and keeps only the last. */}
                  {mark ? <span className={`accent-word hl-sweep${lit ? " in" : ""}`}>{w}</span> : w}
                </span>{" "}
              </span>
            ))}
            <span className="enter enter-word relative text-primary-bright" style={{ ["--i" as string]: HEAD.length + 1 }}>
              progress.
              {/* A pen underlines it once the student on the road has taken a step. */}
              <Scribble kind="underline" width={4} className={cn("wait absolute -bottom-[0.2em] left-0 w-[96%]", planned && "in")} />
            </span>
          </h1>

          <p className="enter lede mt-6 max-w-[34rem]" style={{ ["--i" as string]: 5 }}>
            Pick an exam, a job or a skill. Saekhi lays out the road, fits today's step into your real day, and keeps you
            going until you get there.
          </p>

          <div className="enter mt-8 flex flex-wrap items-center gap-x-6 gap-y-4" style={{ ["--i" as string]: 7 }}>
            <Button href="#join" size="lg" arrow className="max-sm:w-full">
              Join the Android beta
            </Button>
            <Button href="#how" variant="link" className="text-base">
              See how it works &darr;
            </Button>
          </div>
          <p className="enter mt-6 font-hand text-lg text-pencil" style={{ ["--i" as string]: 9 }}>
            free Android beta · works offline · {EVERYTHING_COUNT} things it does today · it's said SAY-khee
          </p>
        </div>

        <div className="enter" style={{ ["--i" as string]: 4 }}>
          <GoalToPlan onDone={onDone} />
        </div>
      </div>
    </section>
  );
}
