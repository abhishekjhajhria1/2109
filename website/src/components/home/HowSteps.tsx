import type { ReactNode } from "react";
import { ArrowRight, BellRing, Check, Search } from "lucide-react";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Reveal } from "@/components/site/Reveal";
import { cn } from "@/lib/utils";

/*
 * How Saekhi works, in three steps, straight after the first screen (the
 * owner, 30 Oct 2026: "... and then understand our project easily", choosing
 * "Yes, 3 steps"). Each step carries a small drawing of the app doing it, in
 * the app's own paper and ink. Everything drawn works today; saying a goal in
 * your own words is Saekhi Horizon, and says so.
 */

function Mini({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <div aria-hidden="true" className={cn("phone-screen rounded-2xl bg-paper p-3.5 font-app text-ink shadow-card", className)}>
      {children}
    </div>
  );
}

function Row({ at, title, sub, on }: { at: string; title: string; sub: string; on?: boolean }) {
  return (
    <div className={cn("flex items-start gap-2.5 rounded-lg px-2 py-1.5", on && "bg-white shadow-[0_6px_14px_-10px_rgb(0_0_0/0.5)]")}>
      <span className={cn("w-9 shrink-0 text-[11px] font-semibold tabular-nums", on ? "text-primary" : "text-ink-soft")}>{at}</span>
      <span className="min-w-0 border-l border-ink-line pl-2.5">
        <span className="block truncate text-[12px] font-semibold leading-tight">{title}</span>
        <span className="block truncate text-[10.5px] text-ink-soft">{sub}</span>
      </span>
    </div>
  );
}

const STEPS: { title: string; body: string; art: ReactNode }[] = [
  {
    title: "Tell it your goal",
    body: "An exam, a job, a skill: pick it from 83 roadmaps, and Saekhi lays the road, one step at a time.",
    art: (
      <Mini>
        <div className="flex items-center gap-2 rounded-lg bg-white px-2.5 py-1.5 text-[12px]">
          <Search className="h-3.5 w-3.5 text-ink-soft" />
          <span className="font-medium">CAT</span>
        </div>
        <div className="mt-2 flex items-center gap-2.5 rounded-lg bg-primary/10 px-2.5 py-2">
          <span className="grid h-5 w-5 shrink-0 place-items-center rounded-full bg-primary text-white">
            <Check className="h-3 w-3" strokeWidth={3} />
          </span>
          <span className="min-w-0 flex-1">
            <span className="block text-[12px] font-semibold leading-tight">CAT Quant</span>
            <span className="block truncate text-[10.5px] text-ink-soft">48 steps, in order</span>
          </span>
          <span className="text-[10.5px] font-semibold">Following</span>
        </div>
        <p className="mt-2.5 flex items-center gap-1.5 text-[10.5px] text-[hsl(44_100%_27%)]">
          <HorizonMark className="h-3 w-3" /> Soon, just say it: Saekhi Horizon
        </p>
      </Mini>
    ),
  },
  {
    title: "It plans every day around your life",
    body: "Classes, deadlines and the messages you keep go in. Today's step fits around all of it, at the hour you chose.",
    art: (
      <Mini>
        <p className="px-2 text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Today</p>
        <div className="mt-1 space-y-0.5">
          <Row at="09:00" title="CN quiz" sub="LT-1 · from WhatsApp" />
          <Row at="18:00" title="Integers" sub="20 minutes · your road" on />
          <Row at="19:00" title="Call Mum" sub="Said aloud" />
        </div>
      </Mini>
    ),
  },
  {
    title: "It keeps you going until you get there",
    body: "It teaches each step, reminds you at the right moment, brings back what you'd forget, and gets you back on track when the week falls apart.",
    art: (
      <Mini>
        <div className="flex items-start gap-2 rounded-xl bg-white p-2.5 shadow-[0_6px_14px_-10px_rgb(0_0_0/0.5)]">
          <BellRing className="mt-0.5 h-3.5 w-3.5 shrink-0 text-primary" />
          <span className="min-w-0">
            <span className="block text-[12px] font-semibold leading-tight">Time for Integers</span>
            <span className="block text-[10.5px] text-ink-soft">About 20 minutes, then six cards.</span>
          </span>
        </div>
        <div className="mt-2 flex items-center gap-2 px-1 text-[11px]">
          <span className="grid h-4 w-4 place-items-center rounded-full bg-[hsl(141_40%_38%)] text-white">
            <Check className="h-2.5 w-2.5" strokeWidth={3} />
          </span>
          <span className="font-semibold">Integers</span>
          <span className="text-ink-soft">learned · back on Sunday</span>
        </div>
        <div className="mt-1.5 flex items-center gap-2 px-1 text-[11px]">
          <span className="h-4 w-4 rounded-full border-2 border-primary" />
          <span className="font-semibold">Factors and multiples</span>
          <span className="text-primary">next</span>
        </div>
      </Mini>
    ),
  },
];

export function HowSteps() {
  return (
    <section id="how" className="section pt-8 md:pt-12" aria-labelledby="how-title">
      <div className="container">
        <Reveal className="max-w-2xl">
          <p className="eyebrow">How Saekhi works</p>
          <h2 id="how-title" className="h-section mt-4">
            Pick a goal. <span className="accent-word text-primary-bright">Saekhi does the rest.</span>
          </h2>
        </Reveal>
        <ol className="mt-12 grid gap-5 lg:grid-cols-3 lg:gap-8">
          {STEPS.map((s, i) => (
            <Reveal as="li" key={s.title} delay={i * 110} className="relative flex flex-col">
              <div className="flex items-baseline gap-3">
                <span className="font-display text-5xl font-extrabold leading-none text-primary-bright tabular-nums">{i + 1}</span>
                <h3 className="font-display text-xl font-bold leading-tight md:text-2xl">{s.title}</h3>
              </div>
              <p className="mt-3 leading-relaxed text-muted-foreground">{s.body}</p>
              <div className="mt-5">{s.art}</div>
              {i < STEPS.length - 1 && (
                <ArrowRight
                  aria-hidden="true"
                  className="absolute -right-7 top-3 hidden h-5 w-5 text-muted-foreground/60 lg:block"
                />
              )}
            </Reveal>
          ))}
        </ol>
      </div>
    </section>
  );
}
