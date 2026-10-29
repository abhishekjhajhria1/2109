import { useCallback, useState } from "react";
import { Bookmark, FileText, Gift, Hand, Images, Laptop, Mic, Power, ScanLine, Share2, Smartphone, TextCursor, Users, WifiOff } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Pill } from "@/components/ui/badge";
import { ChaosToPlan } from "./ChaosToPlan";
import { cn } from "@/lib/utils";

const TRUST = [
  { icon: Users, text: "15 students use it every day" },
  { icon: Gift, text: "Free in the beta" },
  { icon: WifiOff, text: "Works offline" },
  { icon: Hand, text: "Nothing kept without your tap" },
];

export function Hero() {
  const [planned, setPlanned] = useState(false);
  const onDone = useCallback((done: boolean) => setPlanned(done), []);
  return (
    <section className="grain relative overflow-hidden pb-10 pt-28 md:pt-36">
      <div aria-hidden="true" className="absolute inset-0 -z-10 bg-aurora" />
      <div className="container grid items-center gap-x-6 gap-y-12 lg:grid-cols-[1.05fr_1fr]">
        <div className="relative z-20 max-w-[640px] lg:col-start-1 lg:row-start-1 lg:self-end">
          <Pill className="text-foreground">
            <span className="relative flex h-2 w-2">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-live opacity-60" />
              <span className="relative inline-flex h-2 w-2 rounded-full bg-live" />
            </span>
            Android beta &middot; for college students
          </Pill>

          <h1 className="mt-6 text-[2.75rem] font-extrabold leading-[1.02] sm:text-6xl lg:text-[5rem]">
            The personal assistant that turns{" "}
            <span className="accent-word bg-gradient-to-r from-chaos-coral to-chaos-amber bg-clip-text pr-1 text-transparent">
              chaos
            </span>{" "}
            into a&nbsp;
            <span className="relative inline-block text-primary">
              plan.
              {/* Ink drawn under the word once the plan on the phone is made. */}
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

          <p className="lede mt-6 max-w-[34rem]">
            Saekhi catches what comes at you from everywhere, plans your day around it, and keeps up when things change.
          </p>

          <div className="mt-8 flex flex-wrap items-center gap-3">
            <Button href="#join" size="lg" arrow className="max-sm:w-full">
              Join the Android beta
            </Button>
            <Button href="#how" variant="ghost" size="lg" className="max-sm:w-full">
              See how it works
            </Button>
          </div>
          <p className="mt-4 text-sm text-muted-foreground">
            Saekhi is said <b className="font-semibold text-foreground">SAY-khee</b>.
          </p>

        </div>

        <div className="lg:col-start-2 lg:row-span-2 lg:row-start-1">
          <ChaosToPlan onDone={onDone} />
        </div>

        <ul className="grid grid-cols-2 gap-x-6 gap-y-3 text-sm text-muted-foreground sm:flex sm:flex-wrap lg:col-start-1 lg:row-start-2 lg:self-start">
          {TRUST.map(({ icon: Icon, text }) => (
            <li key={text} className="flex items-center gap-2">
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
    <section aria-label="Ways to hand Saekhi something" className="border-y bg-surface/40 py-6">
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
