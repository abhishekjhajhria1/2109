import { useEffect, useRef, useState } from "react";
import { Status } from "@/components/ui/badge";
import { Phone } from "@/components/site/Phone";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { DayScreen } from "@/components/site/DayScreens";
import { Walker } from "@/components/site/Scenes";
import { BEATS } from "@/content/home";
import { cn } from "@/lib/utils";

/**
 * One Thursday, played as you scroll (the owner, 30 Oct 2026: "more animations
 * maybe working with scroll that show other functionality of our app"). On a
 * wide screen the phone stays put while the moments pass beside it, the clock
 * moves and the student walks the day's line; on a phone, and without
 * scripts, each moment carries its own screen. Only opacity and transform
 * move, so it scrolls smoothly.
 */
export function DayStory() {
  const [active, setActive] = useState(0);
  const [walking, setWalking] = useState(false);
  const steps = useRef<(HTMLLIElement | null)[]>([]);

  useEffect(() => {
    const io = new IntersectionObserver(
      (entries) => {
        for (const e of entries) if (e.isIntersecting) setActive(Number((e.target as HTMLElement).dataset.i));
      },
      { rootMargin: "-45% 0px -50% 0px" },
    );
    steps.current.forEach((el) => el && io.observe(el));
    return () => io.disconnect();
  }, []);

  // The student walks while the day moves on, then stands.
  useEffect(() => {
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    setWalking(true);
    const t = window.setTimeout(() => setWalking(false), 700);
    return () => window.clearTimeout(t);
  }, [active]);

  const at = BEATS[active];
  const progress = (active / (BEATS.length - 1)) * 100;

  return (
    <section id="day" className="lazy-section band-ink section overflow-x-clip border-y" aria-labelledby="day-title">
      <div className="container">
        <SectionHead
          eyebrow="A day with Saekhi"
          title={<span id="day-title">Watch a messy day go right.</span>}
          lede="Thursday: a quiz that moves, a lab record, a shortlist and an interview. Follow it through, and see what Saekhi does at each moment."
        />

        <p className="mt-8 text-sm text-muted-foreground lg:hidden" aria-hidden="true">
          Swipe through the day &rarr;
        </p>
        <div className="mt-4 grid gap-10 lg:mt-6 lg:grid-cols-[minmax(0,1fr)_340px] lg:gap-20">
          <ol className="-mx-4 flex snap-x snap-mandatory gap-4 overflow-x-auto px-4 pb-4 [scrollbar-width:none] lg:mx-0 lg:block lg:overflow-visible lg:px-0 lg:pb-0">
            {BEATS.map((b, i) => (
              <li
                key={b.time}
                ref={(el) => {
                  steps.current[i] = el;
                }}
                data-i={i}
                className="w-[84%] shrink-0 snap-center rounded-3xl border bg-surface/60 p-5 sm:w-[60%] lg:flex lg:min-h-[78vh] lg:w-auto lg:items-center lg:rounded-none lg:border-0 lg:bg-transparent lg:p-0"
              >
                <Reveal className="w-full">
                  <p className="flex flex-wrap items-center gap-x-3 gap-y-2">
                    <span
                      className={cn(
                        "rounded-full px-3 py-1 font-app text-sm font-semibold tabular-nums transition-colors duration-500",
                        i === active ? "bg-surface-2 text-primary-bright lg:bg-primary-bright lg:text-background" : "bg-surface-2 text-primary-bright",
                      )}
                    >
                      {b.time}
                    </span>
                    <span className="eyebrow">{b.label}</span>
                    {b.coming && <Status state="next" />}
                  </p>
                  <h3 className="mt-4 max-w-xl font-display text-2xl font-bold leading-tight md:text-5xl lg:mt-5">{b.title}</h3>
                  <p className="mt-3 max-w-xl leading-relaxed text-muted-foreground lg:lede lg:mt-4">{b.body}</p>
                  <div className="mt-6 lg:hidden">
                    <Phone className="mx-auto w-[210px]">
                      <DayScreen kind={b.screen} />
                    </Phone>
                  </div>
                </Reveal>
              </li>
            ))}
          </ol>

          <div className="relative hidden lg:block" aria-hidden="true">
            <div className="sticky top-[10vh] pb-10">
              <div className="flex items-end justify-between">
                <p className="font-app text-6xl font-medium tabular-nums tracking-tight">{at.time}</p>
                <p className="pb-2 text-sm text-muted-foreground">Thursday</p>
              </div>
              {/* The day's line, with the student walking it. */}
              <div className="relative mt-5 h-14">
                <div className="absolute inset-x-0 bottom-1 h-px bg-border" />
                <div
                  className="absolute bottom-1 left-0 h-px w-full origin-left bg-primary-bright transition-transform duration-700 ease-out"
                  style={{ transform: `scaleX(${progress / 100})` }}
                />
                {BEATS.map((b, i) => (
                  <span
                    key={b.time}
                    className={cn(
                      "absolute bottom-[1px] h-2 w-2 -translate-x-1/2 translate-y-1/2 rounded-full transition-colors duration-500",
                      i <= active ? "bg-primary-bright" : "bg-border",
                    )}
                    style={{ left: `${(i / (BEATS.length - 1)) * 100}%` }}
                  />
                ))}
                <div className="absolute inset-0 transition-transform duration-700 ease-out" style={{ transform: `translateX(${progress}%)` }}>
                  <Walker walking={walking} className="absolute bottom-2 left-0 w-7 -translate-x-1/2" />
                </div>
              </div>
              <Phone className="mt-6 w-[300px]">
                {BEATS.map((b, i) => (
                  <div
                    key={b.time}
                    className={cn(
                      "absolute inset-0 transition-[opacity,transform] duration-500 ease-out",
                      i === active ? "opacity-100" : "pointer-events-none translate-y-3 scale-[0.98] opacity-0",
                    )}
                  >
                    <DayScreen kind={b.screen} />
                  </div>
                ))}
              </Phone>
              <p className="mt-4 text-center text-sm text-muted-foreground">
                {at.label}
                {at.coming ? " · Next" : ""}
              </p>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
