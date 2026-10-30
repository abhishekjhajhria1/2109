import { useCallback, useEffect, useState } from "react";
import { Bookmark, FileText, Hand, Route, Images, ListChecks, Laptop, Mic, Power, ScanLine, Share2, Smartphone, TextCursor, WifiOff } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Status } from "@/components/ui/badge";
import { GoalToPlan } from "./GoalToPlan";
import { cn } from "@/lib/utils";
import { EVERYTHING_COUNT } from "@/content/home";

const TRUST = [
  { icon: ListChecks, text: `${EVERYTHING_COUNT} things it does today` },
  { icon: Route, text: "83 roadmaps" },
  { icon: WifiOff, text: "Free Android beta, works offline" },
  { icon: Hand, text: "Nothing kept without your tap" },
];

/**
 * The student's own problem, one line at a time, above the promise (the
 * owner, 30 Oct 2026: "can't this site be made in such a way that users
 * understand and relates to ps in first glance"). Each is one Saekhi answers
 * today. Every line sits in the same grid cell, so a change never moves the
 * page; a screen reader hears the first one, and reduced motion keeps it.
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
    <p className="enter font-display text-xl italic leading-snug text-foreground/75 sm:text-2xl" style={{ ["--i" as string]: 0 }}>
      <span className="sr-only">{PAINS[0]}</span>
      <span aria-hidden="true" className="grid">
        {PAINS.map((p, k) => (
          <span
            key={p}
            className={cn(
              "[grid-area:1/1] transition-[opacity,transform] duration-500 ease-out",
              k === at ? "translate-y-0 opacity-100" : "pointer-events-none translate-y-2 opacity-0",
            )}
          >
            {p}
          </span>
        ))}
      </span>
    </p>
  );
}

export function Hero() {
  const [planned, setPlanned] = useState(false);
  const onDone = useCallback((done: boolean) => setPlanned(done), []);
  const head: [string, string?][] = [
    ["Your"],
    ["AI"],
    ["that"],
    ["turns"],
    ["a"],
    ["goal", "goal"],
    ["into"],
    ["a"],
    ["plan,"],
    ["and"],
    ["a"],
    ["plan"],
    ["into"],
  ];
  return (
    <section data-loop="" className="relative overflow-hidden pb-10 pt-28 md:pt-36">
      <div aria-hidden="true" className="absolute inset-0 -z-10 bg-aurora" />
      <div className="container grid items-center gap-x-6 gap-y-12 lg:grid-cols-[1.05fr_1fr]">
        <div className="relative z-20 max-w-[660px] lg:col-start-1 lg:row-start-1 lg:self-end">
          <Pains />

          <h1 className="mt-4 text-[2.5rem] font-extrabold leading-[1.04] sm:text-[3.5rem] lg:text-[4.25rem]">
            {head.map(([w, accent], i) => (
              <span key={i}>
                <span className="enter enter-word" style={{ ["--i" as string]: i + 1 }}>
                  {accent ? (
                    <span className="accent-word bg-gradient-to-r from-chaos-coral to-chaos-amber bg-clip-text pr-1 text-transparent">
                      {w}
                    </span>
                  ) : (
                    w
                  )}
                </span>{" "}
              </span>
            ))}
            <span className="enter enter-word relative text-primary-bright" style={{ ["--i" as string]: head.length + 1 }}>
              progress.
              {/* Ink drawn under the word once the student on the road has taken a step. */}
              <svg
                aria-hidden="true"
                viewBox="0 0 200 24"
                preserveAspectRatio="none"
                className="absolute -bottom-[0.12em] left-0 h-[0.32em] w-[96%] overflow-visible"
              >
                <path
                  d="M4 15 C40 7 92 5 150 9 C170 10 184 12 196 15 M28 19 C70 14 120 14 168 17"
                  pathLength={1}
                  className={cn("ink-draw", planned && "drawn")}
                  fill="none"
                  stroke="currentColor"
                  strokeWidth={5}
                  strokeLinecap="round"
                />
              </svg>
            </span>
          </h1>

          <p className="enter lede mt-6 max-w-[36rem]" style={{ ["--i" as string]: 5 }}>
            Pick where you're going: an exam, a job, a skill. Saekhi lays out the road, fits today's step around your
            routine and everything else your day throws at you, teaches it, and brings it back before you forget. Made for
            students; useful to anyone with a full day.
          </p>

          <div className="enter mt-8 flex flex-wrap items-center gap-3" style={{ ["--i" as string]: 7 }}>
            <Button href="#join" size="lg" arrow className="max-sm:w-full">
              Join the Android beta
            </Button>
            <Button href="#how" variant="ghost" size="lg" className="max-sm:w-full">
              See how it works
            </Button>
          </div>
          <p
            className="enter mt-5 flex max-w-[36rem] items-start gap-2.5 rounded-2xl border border-coming/50 bg-coming/5 px-4 py-3 text-sm leading-snug text-muted-foreground"
            style={{ ["--i" as string]: 9 }}
          >
            <Status state="building" className="mt-px" />
            <span>
              Saekhi Horizon, our cloud AI: say any goal in your own words, and it drafts your road around your week.
            </span>
          </p>
          <p className="enter mt-4 text-sm text-muted-foreground" style={{ ["--i" as string]: 10 }}>
            Saekhi is said <b className="font-semibold text-foreground">SAY-khee</b>.
          </p>
        </div>

        <div className="enter lg:col-start-2 lg:row-span-2 lg:row-start-1" style={{ ["--i" as string]: 4 }}>
          <GoalToPlan onDone={onDone} />
        </div>

        <ul className="grid grid-cols-2 gap-x-6 gap-y-3 text-sm text-muted-foreground sm:flex sm:flex-wrap lg:col-start-1 lg:row-start-2 lg:self-start">
          {TRUST.map(({ icon: Icon, text }, i) => (
            <li key={text} className="enter flex items-center gap-2" style={{ ["--i" as string]: 11 + i }}>
              <Icon className="h-4 w-4 shrink-0 text-primary-bright" aria-hidden="true" />
              {text}
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}

const WAYS = [
  { icon: Share2, text: "Share from any app" },
  { icon: TextCursor, text: "Selected text" },
  { icon: Smartphone, text: "The screen, from a tile" },
  { icon: Power, text: "Hold the power button" },
  { icon: Images, text: "Photos" },
  { icon: ScanLine, text: "Page scans" },
  { icon: FileText, text: "PDFs" },
  { icon: Bookmark, text: "Bookmarks" },
  { icon: Mic, text: "Your voice" },
  { icon: Laptop, text: "The browser" },
];

/** The ways in, moving past - each one Live today. */
export function WaysIn() {
  return (
    <section data-loop="" aria-label="Ways to hand Saekhi something" className="border-y bg-surface/40 py-6">
      <div className="container flex items-center gap-6">
        <p className="hidden shrink-0 text-xs font-semibold uppercase tracking-[0.16em] text-muted-foreground md:block">
          Hand it anything
        </p>
        <div className="relative min-w-0 flex-1 overflow-hidden [mask-image:linear-gradient(90deg,transparent,#000_8%,#000_92%,transparent)]">
          <ul className="flex w-max animate-marquee gap-3 motion-reduce:w-auto motion-reduce:flex-wrap">
            {[...WAYS, ...WAYS].map(({ icon: Icon, text }, i) => (
              <li
                key={i}
                aria-hidden={i >= WAYS.length ? true : undefined}
                className="flex items-center gap-2 whitespace-nowrap rounded-full border bg-surface-2 px-4 py-2 text-sm text-foreground/90"
              >
                <Icon className="h-4 w-4 text-primary-bright" aria-hidden="true" />
                {text}
              </li>
            ))}
          </ul>
        </div>
      </div>
    </section>
  );
}
