import { useCallback, useState } from "react";
import { Bookmark, FileText, Gift, Hand, Images, ListChecks, Laptop, Mic, Power, ScanLine, Share2, Smartphone, TextCursor, Users, WifiOff } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Pill } from "@/components/ui/badge";
import { ChaosToPlan } from "./ChaosToPlan";
import { cn } from "@/lib/utils";
import { EVERYTHING_COUNT } from "@/content/home";

const TRUST = [
  { icon: Users, text: "15 students use it every day" },
  { icon: ListChecks, text: `${EVERYTHING_COUNT} things it does today` },
  { icon: Gift, text: "Free in the beta" },
  { icon: WifiOff, text: "Works offline" },
  { icon: Hand, text: "Nothing kept without your tap" },
];

export function Hero() {
  const [planned, setPlanned] = useState(false);
  const onDone = useCallback((done: boolean) => setPlanned(done), []);
  return (
    <section data-loop="" className="relative overflow-hidden pb-10 pt-28 md:pt-36">
      <div aria-hidden="true" className="absolute inset-0 -z-10 bg-aurora" />
      <div className="container grid items-center gap-x-6 gap-y-12 lg:grid-cols-[1.05fr_1fr]">
        <div className="relative z-20 max-w-[640px] lg:col-start-1 lg:row-start-1 lg:self-end">
          <Pill className="enter text-foreground">
            <span className="relative flex h-2 w-2">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-live opacity-60" />
              <span className="relative inline-flex h-2 w-2 rounded-full bg-live" />
            </span>
            Android beta &middot; AI on your phone, not in a cloud
          </Pill>

          <h1 className="mt-6 text-[2.75rem] font-extrabold leading-[1.02] sm:text-6xl lg:text-[5rem]">
            {["The", "personal", "assistant", "that", "turns"].map((w, i) => (
              <span key={w}>
                <span className="enter enter-word" style={{ ["--i" as string]: i + 1 }}>
                  {w}
                </span>{" "}
              </span>
            ))}
            <span className="enter enter-word" style={{ ["--i" as string]: 6 }}>
              <span className="accent-word bg-gradient-to-r from-chaos-coral to-chaos-amber bg-clip-text pr-1 text-transparent">
                chaos
              </span>
            </span>{" "}
            <span className="enter enter-word" style={{ ["--i" as string]: 7 }}>
              into
            </span>{" "}
            <span className="whitespace-nowrap">
              <span className="enter enter-word" style={{ ["--i" as string]: 8 }}>
                a
              </span>{" "}
            <span className="enter enter-word relative text-primary" style={{ ["--i" as string]: 9 }}>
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
            </span>
          </h1>

          <p className="enter lede mt-6 max-w-[34rem]" style={{ ["--i" as string]: 11 }}>
            Saekhi catches what comes at you from everywhere, plans your day, reminds you at the right moment and keeps up
            when things change. Then it helps you do your best, a step closer to your goal every day. Made for students;
            useful to anyone with a full day.
          </p>

          <div className="enter mt-8 flex flex-wrap items-center gap-3" style={{ ["--i" as string]: 12 }}>
            <Button href="#join" size="lg" arrow className="max-sm:w-full">
              Join the Android beta
            </Button>
            <Button href="#day" variant="ghost" size="lg" className="max-sm:w-full">
              See how it works
            </Button>
          </div>
          <p className="enter mt-4 text-sm text-muted-foreground" style={{ ["--i" as string]: 13 }}>
            Saekhi is said <b className="font-semibold text-foreground">SAY-khee</b>.
          </p>

        </div>

        <div className="enter lg:col-start-2 lg:row-span-2 lg:row-start-1" style={{ ["--i" as string]: 4 }}>
          <ChaosToPlan onDone={onDone} />
        </div>

        <ul className="grid grid-cols-2 gap-x-6 gap-y-3 text-sm text-muted-foreground sm:flex sm:flex-wrap lg:col-start-1 lg:row-start-2 lg:self-start">
          {TRUST.map(({ icon: Icon, text }, i) => (
            <li key={text} className="enter flex items-center gap-2" style={{ ["--i" as string]: 14 + i }}>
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
