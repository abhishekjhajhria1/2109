import { useState } from "react";
import { AnimatePresence, m, useReducedMotion } from "framer-motion";
import { Check, Plus } from "lucide-react";
import { Lens } from "@/components/site/Lens";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { cn } from "@/lib/utils";
import { TUESDAY, TUESDAY_HELD } from "@/content/work";

/*
 * One Tuesday, two ways (the owner, 19 Nov 2026: "add some creativity explain
 * more what we do and how important we are for our user like how much they
 * need us"). The same working day, carried in your head and then carried by
 * Saekhi. A meter counts what you are still holding; a mind holds about four
 * things at once (Cowan 2001, cited in the section above), so the dots past
 * four turn warm. Every "with" line is a feature in the beta today.
 */

type Mode = "without" | "with";
const MODES: { id: Mode; label: string }[] = [
  { id: "without", label: "Without Saekhi" },
  { id: "with", label: "With Saekhi" },
];
const MIND = 4;

/** What you are holding after each turn of the day, without Saekhi. */
const RUNNING = TUESDAY.reduce<number[]>((acc, t) => [...acc, (acc.at(-1) ?? 0) + t.held], []);

export function TwoWays() {
  const [mode, setMode] = useState<Mode>("without");
  const still = useReducedMotion();
  const held = mode === "without" ? TUESDAY_HELD : 0;

  return (
    <section id="tuesday" className="section" aria-labelledby="tuesday-title">
      <div className="container">
        <SectionHead
          eyebrow="One Tuesday, two ways"
          title={
            <span id="tuesday-title">
              The same day. <span className="text-gradient">Only one of them you carry.</span>
            </span>
          }
          lede="An example working day, played twice. Switch it, and watch what you're left holding."
        />

        <div className="mt-10 grid gap-6 lg:grid-cols-[minmax(0,20rem)_minmax(0,1fr)] lg:gap-10">
          {/* The switch and the meter: beside the day on wide screens, above it on a phone. */}
          <div className="lg:sticky lg:top-28 lg:self-start">
            <div role="tablist" aria-label="Play the day" className="liquid glint relative flex w-fit max-w-full gap-1 rounded-full p-1">
              <Lens index={MODES.findIndex((x) => x.id === mode)} />
              {MODES.map((x) => (
                <button
                  key={x.id}
                  type="button"
                  role="tab"
                  aria-selected={x.id === mode}
                  aria-controls="tuesday-day"
                  data-lens-item=""
                  onClick={() => setMode(x.id)}
                  className={cn(
                    "relative z-10 inline-flex min-h-11 items-center rounded-full px-4 py-2 text-sm font-medium transition-colors duration-300",
                    x.id === mode ? "text-foreground" : "text-muted-foreground hover:text-foreground",
                  )}
                >
                  {x.label}
                </button>
              ))}
            </div>

            <Reveal className="card mt-5 p-6" aria-live="polite">
              <p className="text-xs font-semibold uppercase tracking-[0.12em] text-muted-foreground">
                {mode === "without" ? "Still in your head at 22:30" : "Held by Saekhi, not by you"}
              </p>
              <p className="mt-2 flex items-baseline gap-2">
                <span className={cn("font-display text-[3.4rem] leading-none tabular-nums transition-colors", mode === "without" ? "text-coming" : "text-live")}>
                  {mode === "without" ? held : TUESDAY_HELD}
                </span>
                <span className="text-sm text-muted-foreground">{mode === "without" ? "open loops" : "things, kept and timed"}</span>
              </p>
              <div className="mt-5 flex flex-wrap gap-1.5" aria-hidden="true">
                {Array.from({ length: TUESDAY_HELD }, (_, i) => (
                  <span
                    key={i}
                    className={cn(
                      "h-3 w-3 rounded-full border transition-colors duration-500",
                      mode === "with"
                        ? "border-live/40 bg-live/15"
                        : i < MIND
                          ? "border-primary bg-primary"
                          : "border-coming bg-coming",
                    )}
                    style={{ transitionDelay: still ? "0ms" : `${i * 35}ms` }}
                  />
                ))}
              </div>
              <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
                {mode === "without"
                  ? `A mind holds about ${MIND} things at once. By evening this day hands you ${TUESDAY_HELD}.`
                  : "Each one has a time, a reminder or a place on the plan. Your head is free for the work."}
              </p>
            </Reveal>
          </div>

          <ol id="tuesday-day" role="tabpanel" aria-label={mode === "without" ? "The day without Saekhi" : "The day with Saekhi"} className="relative space-y-3">
            <span aria-hidden="true" className="absolute bottom-6 left-[5.35rem] top-6 hidden w-px bg-border sm:block" />
            {TUESDAY.map((t, i) => (
              <li key={t.id} className="relative sm:grid sm:grid-cols-[auto_minmax(0,1fr)] sm:gap-6">
                <span className="relative z-10 mt-4 hidden w-[4.6rem] text-right text-sm font-semibold tabular-nums text-muted-foreground sm:block">
                  {t.time}
                </span>
                <div className={cn("card min-w-0 p-5 transition-colors duration-500", mode === "with" && "border-live/25")}>
                  <p className="font-medium leading-snug">
                    <span className="mr-2 text-sm font-semibold tabular-nums text-muted-foreground sm:hidden">{t.time}</span>
                    {t.happens}
                  </p>
                  <AnimatePresence mode="wait" initial={false}>
                    <m.div
                      key={mode}
                      initial={still ? false : { opacity: 0, y: 6 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={still ? undefined : { opacity: 0, y: -4 }}
                      transition={{ duration: 0.28, delay: still ? 0 : i * 0.045 }}
                      className="mt-2.5"
                    >
                      {mode === "without" ? (
                        <div className="flex flex-col items-start gap-2 sm:flex-row sm:justify-between sm:gap-4">
                          <p className="min-w-0 text-[0.97rem] leading-relaxed text-muted-foreground sm:flex-1">{t.without}</p>
                          {t.held > 0 && (
                            <span
                              className={cn(
                                "inline-flex shrink-0 items-center gap-1 rounded-full border px-2 py-0.5 text-xs font-semibold tabular-nums",
                                RUNNING[i] > MIND ? "border-coming/40 bg-coming/10 text-coming" : "border-border text-muted-foreground",
                              )}
                            >
                              <Plus className="h-3 w-3" aria-hidden="true" />
                              {t.held} · holding {RUNNING[i]}
                            </span>
                          )}
                        </div>
                      ) : (
                        <div>
                          <span className="inline-flex items-center gap-1.5 rounded-full bg-live/10 px-2.5 py-0.5 text-xs font-semibold text-live">
                            <Check className="h-3 w-3" aria-hidden="true" />
                            {t.feature}
                          </span>
                          <p className="mt-2 text-[0.97rem] leading-relaxed">{t.with}</p>
                        </div>
                      )}
                    </m.div>
                  </AnimatePresence>
                </div>
              </li>
            ))}
          </ol>
        </div>
        <p className="mt-8 text-center text-sm text-muted-foreground">
          An example day, not a measurement. Every line under <em>With Saekhi</em> works in the beta today.
        </p>
      </div>
    </section>
  );
}
