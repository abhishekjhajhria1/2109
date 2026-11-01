import { useEffect, useState, type ReactNode } from "react";
import {
  BellRing,
  BookMarked,
  Camera,
  FileText,
  Flag,
  Image,
  Link2,
  Mail,
  MessageCircle,
  Mic,
  Power,
  RefreshCcw,
  ScanLine,
  type LucideIcon,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Ornament, Sunrise } from "./Sunrise";
import { cn } from "@/lib/utils";
import { SHOW_FROM, formatCount, useWaitlistCount } from "@/lib/waitlist";

/**
 * The first screen, in the manner of sarvam.ai (the owner, 1 Nov 2026): the
 * headline centred over a sunrise, a fine ornament above it, two pill
 * buttons, and the proof under it. The student's own problem still comes
 * first, one line at a time, in the place sarvam.ai keeps its label (the
 * owner, 30 Oct 2026, chose "Problem line above headline").
 *
 * Round it, on a wide screen, four panes of glass float over the sunrise -
 * each a real thing Saekhi does in the beta today: a date found in a shared
 * message, the ring at the routine's hour, a step on the road, a card brought
 * back before it fades.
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

const HEAD: [string, boolean?][] = [
  ["Your"], ["AI"], ["that"], ["turns"], ["a"], ["goal", true], ["into"], ["a"], ["plan,"], ["and"], ["a"], ["plan"], ["into"], ["progress.", true],
];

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

function Float({ icon: I, from, title, sub, className, t, d, children }: { icon: LucideIcon; from: string; title: string; sub: string; className: string; t: string; d: string; children?: ReactNode }) {
  return (
    <div aria-hidden="true" className={cn("absolute hidden w-[232px] xl:block", className)}>
      <div className="bob" style={{ ["--t" as string]: t, ["--d" as string]: d }}>
        <div className="liquid rounded-[1.4rem] p-3.5">
          <p className="flex items-center gap-2 text-[11px] font-medium text-muted-foreground">
            <span className="grid h-6 w-6 place-items-center rounded-full bg-white/80 text-primary shadow-[0_1px_2px_rgb(20_24_60/0.1)]">
              <I className="h-3.5 w-3.5" />
            </span>
            {from}
          </p>
          <p className="mt-2 text-[14px] font-semibold leading-snug">{title}</p>
          <p className="mt-0.5 text-[12.5px] leading-snug text-muted-foreground">{sub}</p>
          {children}
        </div>
      </div>
    </div>
  );
}

export function Hero() {
  return (
    <section data-loop="" className="relative isolate overflow-hidden pb-10 pt-32 md:pt-40" aria-labelledby="hero-title">
      <Sunrise />

      <Float icon={MessageCircle} from="Shared from WhatsApp" title="CN quiz shifted to Thu, 9 am" sub="Found a day, a time and a room." className="left-[3%] top-[30%] 2xl:left-[7%]" t="7s" d="0s">
        <p className="mt-2.5 inline-flex rounded-full bg-primary px-2.5 py-1 text-[11px] font-semibold text-white">Add to Thursday</p>
      </Float>
      <Float icon={BellRing} from="Saekhi · 18:00" title="Time for Integers" sub="About 20 minutes, then six cards." className="left-[6%] top-[62%] 2xl:left-[10%]" t="8s" d="-2s">
        <p className="mt-2 flex gap-4 text-[11.5px] font-semibold text-primary">
          <span>Done</span>
          <span>Later</span>
        </p>
      </Float>
      <Float icon={Flag} from="Your road" title="CAT Quant" sub="Step 2 of 48: Factors and multiples" className="right-[3%] top-[28%] 2xl:right-[7%]" t="7.5s" d="-1s">
        <span className="mt-2.5 block h-1.5 overflow-hidden rounded-full bg-primary/10">
          <span className="block h-full w-[8%] rounded-full bg-primary" />
        </span>
      </Float>
      <Float icon={RefreshCcw} from="Brought back" title="GCD and LCM" sub="Just before you'd forget it, a little further apart each time." className="right-[6%] top-[60%] 2xl:right-[10%]" t="9s" d="-3s" />

      <div className="container relative text-center">
        <Ornament className="enter mx-auto text-white drop-shadow-[0_1px_6px_rgb(180_80_0/0.35)]" />
        <div className="mt-5">
          <Pains />
        </div>

        <h1 id="hero-title" className="mx-auto mt-7 max-w-[14ch] text-[2.85rem] leading-[1.02] tracking-[-0.03em] [font-weight:360] sm:max-w-[15ch] sm:text-[4.1rem] lg:max-w-[16ch] lg:text-[5.1rem]">
          {HEAD.map(([w, mark], i) => (
            <span key={i}>
              <span className={cn("enter enter-word", mark && "accent-word")} style={{ ["--i" as string]: i + 2 }}>
                {w}
              </span>{" "}
            </span>
          ))}
        </h1>

        <p className="enter lede mx-auto mt-7 max-w-[36rem]" style={{ ["--i" as string]: 8 }}>
          Pick an exam, a job or a skill. Saekhi lays out the road, fits today's step into your real day, and keeps you going
          until you get there.
        </p>

        <div className="enter mt-9 flex flex-wrap items-center justify-center gap-3" style={{ ["--i" as string]: 10 }}>
          <Button href="#join" size="lg" arrow className="max-sm:w-full">
            Join the waitlist
          </Button>
          <Button href="#see" variant="ghost" size="lg" className="max-sm:w-full">
            See it work
          </Button>
        </div>
        <div className="enter mt-7" style={{ ["--i" as string]: 12 }}>
          <WaitlistCount />
        </div>
      </div>

      <WaysIn />
    </section>
  );
}

/** Everything that can be handed to Saekhi from another app - each works in the beta today. */
const WAYS: { icon: LucideIcon; label: string }[] = [
  { icon: MessageCircle, label: "Messages" },
  { icon: Image, label: "Screenshots" },
  { icon: Camera, label: "Photos of notices" },
  { icon: FileText, label: "PDFs" },
  { icon: Link2, label: "Links" },
  { icon: Mic, label: "Things you say" },
  { icon: ScanLine, label: "Scanned pages" },
  { icon: Mail, label: "Emails" },
  { icon: BookMarked, label: "Bookmarks" },
  { icon: Power, label: "The screen, from the power button" },
];

function WaysIn() {
  const row = (hidden?: boolean) => (
    <ul className="flex shrink-0 gap-3 pr-3" aria-hidden={hidden || undefined}>
      {WAYS.map(({ icon: I, label }) => (
        <li key={label} className="liquid flex items-center gap-2 whitespace-nowrap rounded-full px-4 py-2 text-sm text-foreground/80">
          <I className="h-4 w-4 text-primary" aria-hidden="true" />
          {label}
        </li>
      ))}
    </ul>
  );
  return (
    <div className="enter relative mt-20 md:mt-24" style={{ ["--i" as string]: 14 }}>
      <p className="text-center text-[0.72rem] font-medium uppercase tracking-[0.2em] text-muted-foreground">
        Hand Saekhi anything, from any app
      </p>
      <div className="fade-x mt-6 overflow-hidden py-2">
        <div className="marquee flex w-max">
          {row()}
          {row(true)}
        </div>
      </div>
    </div>
  );
}
