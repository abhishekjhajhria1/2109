import { useEffect, useRef, useState, type ComponentType } from "react";
import { Status } from "@/components/ui/badge";
import { Phone } from "@/components/site/Phone";
import { CatchScreen, GrowScreen, KeepScreen, PlanScreen } from "@/components/site/Screens";
import { SectionHead } from "@/components/site/Section";
import { Head } from "@/components/site/Scenes";
import { STEPS } from "@/content/home";
import { cn } from "@/lib/utils";

const SCREENS: Record<(typeof STEPS)[number]["screen"], ComponentType> = {
  catch: CatchScreen,
  plan: PlanScreen,
  keep: KeepScreen,
  grow: GrowScreen,
};

/** Four steps scroll past one phone; the phone shows the step in the middle of the screen. */
export function HowItWorks() {
  const [active, setActive] = useState(0);
  const steps = useRef<(HTMLElement | null)[]>([]);

  useEffect(() => {
    const io = new IntersectionObserver(
      (entries) => {
        for (const e of entries) if (e.isIntersecting) setActive(Number((e.target as HTMLElement).dataset.i));
      },
      { rootMargin: "-45% 0px -45% 0px" },
    );
    steps.current.forEach((el) => el && io.observe(el));
    return () => io.disconnect();
  }, []);

  return (
    <section id="how" className="section border-t bg-surface/30" aria-labelledby="how-title">
      <div className="container">
        <SectionHead
          eyebrow="How Saekhi works"
          title={<span id="how-title">Catch it. Plan it. Keep up.</span>}
          lede={
            <>
              Anything marked <Status className="mx-0.5 align-middle" /> works in the beta today.{" "}
              <Status coming className="mx-0.5 align-middle" /> is what I'm building next.
            </>
          }
        />

        <div className="mt-16 grid gap-16 lg:grid-cols-[1fr_340px] lg:gap-24">
          <ol className="space-y-16 lg:space-y-0">
            {STEPS.map((s, i) => {
              const Screen = SCREENS[s.screen];
              return (
                <li
                  key={s.n}
                  ref={(el) => {
                    steps.current[i] = el;
                  }}
                  data-i={i}
                  className={cn(
                    "transition-opacity duration-500 lg:flex lg:min-h-[68vh] lg:flex-col lg:justify-center",
                    active === i ? "lg:opacity-100" : "lg:opacity-40",
                  )}
                >
                  <p className="font-display text-sm font-bold tracking-[0.2em] text-primary-bright">{s.n}</p>
                  <h3 className="mt-2 text-4xl font-bold md:text-5xl">{s.title}</h3>
                  <p className="mt-3 text-xl text-muted-foreground">{s.what}</p>
                  <ul className="mt-6 space-y-3">
                    {s.feats.map((f) => (
                      <li key={f.text} className="flex items-start gap-3">
                        <Status coming={f.coming} className="mt-0.5 w-[5.6rem] justify-center" />
                        <span className={cn("leading-relaxed", f.coming ? "text-muted-foreground" : "text-foreground/90")}>
                          {f.text}
                        </span>
                      </li>
                    ))}
                  </ul>
                  <div aria-hidden="true" className="mx-auto mt-10 w-[230px] lg:hidden">
                    <Phone>
                      <Screen />
                    </Phone>
                  </div>
                </li>
              );
            })}
          </ol>

          <div aria-hidden="true" className="hidden lg:block">
            <div className="sticky top-24">
              <div className="absolute inset-0 -z-10 scale-125 bg-aurora blur-2xl" />
              <Phone>
                {STEPS.map((s, i) => {
                  const Screen = SCREENS[s.screen];
                  return (
                    <div
                      key={s.n}
                      className={cn(
                        "absolute inset-0 transition-all duration-700 ease-out",
                        active === i ? "scale-100 opacity-100" : "scale-[0.97] opacity-0",
                      )}
                    >
                      <Screen />
                    </div>
                  );
                })}
              </Phone>
              {/* The student, peeking at the phone: curious, then reading, then relieved. */}
              <svg viewBox="0 0 120 110" aria-hidden="true" className="absolute -left-20 bottom-12 w-28 text-foreground">
                <path
                  d="M24 104 C24 86 40 76 60 76 C80 76 96 86 96 104"
                  fill="hsl(var(--hoodie))"
                  stroke="currentColor"
                  strokeWidth={3}
                  strokeLinecap="round"
                />
                <Head x={60} y={50} face={["focus", "focus", "calm", "calm"][active] as "focus" | "calm"} turn={14} look={1} scale={0.62} />
              </svg>
              <ol className="mt-6 flex justify-center gap-2">
                {STEPS.map((s, i) => (
                  <li
                    key={s.n}
                    className={cn(
                      "h-1.5 rounded-full transition-all duration-500",
                      active === i ? "w-8 bg-primary-bright" : "w-1.5 bg-border",
                    )}
                  />
                ))}
              </ol>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
