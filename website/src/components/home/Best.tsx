import { useState, type CSSProperties } from "react";
import { AnimatePresence, m } from "framer-motion";
import { Briefcase, Check, GraduationCap, Mic } from "lucide-react";
import { Status } from "@/components/ui/badge";
import { CountUp } from "@/components/site/CountUp";
import { Reveal } from "@/components/site/Reveal";
import { Ref, SectionHead } from "@/components/site/Section";
import { Notice } from "@/components/site/Screens";
import { ClimbScene } from "@/components/site/Scenes";
import { AtlasBlock, PathBlock } from "@/components/home/PathAtlas";
import { LessonBlock } from "@/components/home/Lesson";
import { GOALS, WHY } from "@/content/home";
import { cn } from "@/lib/utils";

const ICONS = { exam: GraduationCap, job: Briefcase, skill: Mic } as const;
const STAGES = ["Your goal", "The road", "Today", "Right now"];

/* The recall chart, drawn once: days across, how much is still remembered up.
   Studied once, memory fades with a stability of 2.8 days. Brought back by
   Saekhi on days 1, 4, 11 and 26, each time it fades more slowly. These are
   the shape of spaced recall, not a measurement of anyone. */
const W = 440;
const H = 230;
const X = (d: number) => 40 + (d / 30) * 384;
const Y = (r: number) => 26 + (1 - r) * 172;
const REVIEWS = [1, 4, 11, 26];
const STABILITY = [2.8, 10.4, 28, 70, 160];

function line(points: [number, number][]) {
  return points.map(([d, r], i) => `${i ? "L" : "M"}${X(d).toFixed(1)} ${Y(r).toFixed(1)}`).join(" ");
}
function fading(from: number, to: number, s: number, last: number): [number, number][] {
  const out: [number, number][] = [];
  for (let d = from; d <= to + 1e-9; d += 0.25) out.push([d, Math.exp(-(d - last) / s)]);
  return out;
}
const ONCE = line(fading(0, 30, STABILITY[0], 0));
const WITH = (() => {
  const pts: [number, number][] = [];
  const marks = [0, ...REVIEWS, 30];
  for (let i = 0; i < marks.length - 1; i++) {
    pts.push(...fading(marks[i], marks[i + 1], STABILITY[i], marks[i]));
    if (i < REVIEWS.length) pts.push([marks[i + 1], 1]);
  }
  return pts;
})();
const WITH_LINE = line(WITH);
const WITH_AREA = `${WITH_LINE} L${X(30)} ${Y(0)} L${X(0)} ${Y(0)} Z`;

function RecallChart() {
  return (
    <svg
      viewBox={`0 0 ${W} ${H + 8}`}
      className="w-full"
      role="img"
      aria-label="An illustration. Studied once, a topic is almost gone within a week. Brought back by Saekhi on days 1, 4, 11 and 26, it fades more slowly each time and stays remembered."
    >
      <defs>
        <linearGradient id="best-area" x1="0" x2="0" y1="0" y2="1">
          <stop offset="0" stopColor="hsl(var(--primary-bright))" stopOpacity="0.28" />
          <stop offset="1" stopColor="hsl(var(--primary-bright))" stopOpacity="0" />
        </linearGradient>
      </defs>
      {[0, 7, 14, 21, 28].map((d) => (
        <g key={d}>
          <line x1={X(d)} x2={X(d)} y1={Y(1)} y2={Y(0)} stroke="hsl(var(--border))" strokeWidth="1" />
          <text x={X(d)} y={H + 2} textAnchor="middle" className="fill-muted-foreground text-[13px]">
            {d === 0 ? "Today" : `Week ${d / 7}`}
          </text>
        </g>
      ))}
      <text x="0" y={Y(1) + 4} className="fill-muted-foreground text-[12px]">
        All
      </text>
      <text x="0" y={Y(0) + 4} className="fill-muted-foreground text-[12px]">
        None
      </text>
      <path d={WITH_AREA} fill="url(#best-area)" className="pop" style={{ "--d": "1600ms" } as CSSProperties} />
      <path
        d={ONCE}
        pathLength={1}
        fill="none"
        stroke="hsl(var(--muted-foreground) / 0.55)"
        strokeWidth="2"
        strokeLinecap="round"
        className="curve"
      />
      <path
        d={WITH_LINE}
        pathLength={1}
        fill="none"
        stroke="hsl(var(--primary-bright))"
        strokeWidth="3"
        strokeLinejoin="round"
        strokeLinecap="round"
        className="curve"
        style={{ "--d": "300ms" } as CSSProperties}
      />
      {REVIEWS.map((d, i) => (
        <g key={d} className="pop" style={{ "--d": `${700 + i * 450}ms` } as CSSProperties}>
          <circle
            cx={X(d)}
            cy={Y(1)}
            r="6"
            fill="hsl(var(--background))"
            stroke="hsl(var(--primary-bright))"
            strokeWidth="2.5"
          />
          <text x={X(d)} y={Y(1) - 12} textAnchor="middle" className="fill-primary-bright text-[12px] font-semibold">
            {i === 0 ? "Day 1" : d}
          </text>
        </g>
      ))}
      <text x={X(8)} y={Y(0.07)} className="fill-muted-foreground text-[13px]">
        Studied once
      </text>
    </svg>
  );
}

/**
 * Your road: the half of Saekhi that helps a person do their best (the owner,
 * 30 Oct 2026: "boost students performance and ... help them improve", then
 * "add ... roadmap thing to and how we will help users to complete those
 * roadmap"). Shown, not promised: a goal down to the one thing now, the Path,
 * a lesson for each step, the Atlas, recall that keeps what is learned, and
 * the three findings each of those rests on - never a grade.
 */
export function Best() {
  const [pick, setPick] = useState(GOALS[0].id);
  const g = GOALS.find((x) => x.id === pick) ?? GOALS[0];
  const Icon = ICONS[g.id as keyof typeof ICONS];

  return (
    <section id="road" className="lazy-section section" aria-labelledby="road-title">
      <div className="container">
        <div className="grid items-end gap-10 lg:grid-cols-[1.5fr_1fr]">
          <SectionHead
            eyebrow="Your road"
            title={
              <span id="road-title">
                Closer to your goal, <span className="accent-word text-primary-bright">every</span> day.
              </span>
            }
            lede="Pick an exam, a job or a skill, or several. Saekhi lays the road in the order each step builds on the last, puts today's step into today, teaches it, and keeps it learned."
          />
          <ClimbScene className="mx-auto w-full max-w-[300px] lg:max-w-[340px]" />
        </div>

        <Reveal className="mt-12">
          <div
            role="tablist"
            aria-label="Pick a goal"
            className="inline-flex flex-wrap gap-2 rounded-full border bg-surface/60 p-1.5"
          >
            {GOALS.map((x) => (
              <button
                key={x.id}
                type="button"
                role="tab"
                aria-selected={x.id === pick}
                aria-controls="best-ladder"
                onClick={() => setPick(x.id)}
                className={cn(
                  "rounded-full px-4 py-2 text-sm font-semibold transition-colors duration-300",
                  x.id === pick ? "bg-foreground text-background" : "text-muted-foreground hover:text-foreground",
                )}
              >
                {x.tab}
              </button>
            ))}
          </div>
        </Reveal>

        <Reveal className="mt-8">
          {/* The four stages as a track on a wide screen; a phone reads each card's own label. */}
          <div aria-hidden="true" className="relative mb-5 hidden grid-cols-4 gap-4 lg:grid">
            <div className="grow-x absolute left-[12.5%] right-[12.5%] top-[7px] h-px bg-primary-bright/60" />
            {STAGES.map((s) => (
              <div key={s} className="relative flex flex-col items-center gap-2">
                <span className="h-3.5 w-3.5 rounded-full border-2 border-primary-bright bg-background" />
                <span className="text-xs font-semibold uppercase tracking-[0.14em] text-muted-foreground">{s}</span>
              </div>
            ))}
          </div>

          <AnimatePresence mode="wait" initial={false}>
            <m.div
              id="best-ladder"
              role="tabpanel"
              aria-label={g.goal}
              key={g.id}
              initial={{ opacity: 0, y: 14 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -10 }}
              transition={{ duration: 0.32, ease: [0.22, 1, 0.36, 1] }}
            >
              <ol className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
                <li className="card flex flex-col p-6">
                  <p className="text-xs font-semibold uppercase tracking-[0.14em] text-muted-foreground lg:hidden">
                    {STAGES[0]}
                  </p>
                  <span className="mt-3 grid h-11 w-11 place-items-center rounded-xl bg-primary-bright/15 text-primary-bright lg:mt-0">
                    <Icon className="h-5 w-5" aria-hidden="true" />
                  </span>
                  <h3 className="mt-4 text-2xl font-bold">{g.goal}</h3>
                  <p className="mt-1 text-sm leading-relaxed text-muted-foreground">{g.blurb}</p>
                  <p className="mt-auto flex items-center gap-2 pt-5 text-xs text-muted-foreground">
                    <Status /> A roadmap in the beta
                  </p>
                </li>

                <li className="card p-6">
                  <p className="text-xs font-semibold uppercase tracking-[0.14em] text-muted-foreground lg:hidden">
                    {STAGES[1]}
                  </p>
                  <ol className="relative mt-3 space-y-4 lg:mt-0">
                    <span aria-hidden="true" className="absolute bottom-2 left-[5px] top-2 w-px bg-border" />
                    {g.road.map((r, i) => (
                      <li key={r} className="relative flex items-start gap-3 pl-0">
                        <span
                          aria-hidden="true"
                          className={cn(
                            "relative mt-1.5 h-[11px] w-[11px] shrink-0 rounded-full border-2",
                            i === 0
                              ? "border-primary-bright bg-primary-bright"
                              : "border-muted-foreground/60 bg-surface",
                          )}
                        />
                        <span className="text-[15px] font-medium leading-snug">
                          {r}
                          {i === 0 && <span className="ml-2 text-xs font-semibold text-primary-bright">next</span>}
                        </span>
                      </li>
                    ))}
                  </ol>
                  <p className="mt-5 text-sm text-muted-foreground">In the order each one builds on the last.</p>
                </li>

                <li className="card p-6">
                  <p className="text-xs font-semibold uppercase tracking-[0.14em] text-muted-foreground lg:hidden">
                    {STAGES[2]}
                  </p>
                  <ul className="mt-3 space-y-3 lg:mt-0">
                    {g.today.map((t) => (
                      <li key={t.time} className="flex gap-3 rounded-xl bg-surface-2 px-3 py-2.5">
                        <span className="w-11 shrink-0 text-sm font-semibold tabular-nums text-primary-bright">
                          {t.time}
                        </span>
                        <span className="text-sm leading-snug">{t.what}</span>
                      </li>
                    ))}
                  </ul>
                  <p className="mt-5 text-sm text-muted-foreground">Planned around your classes and what's due.</p>
                </li>

                <li className="card overflow-hidden p-0">
                  <p className="px-6 pt-6 text-xs font-semibold uppercase tracking-[0.14em] text-muted-foreground lg:hidden">
                    {STAGES[3]}
                  </p>
                  <div className="m-3 rounded-xl bg-[linear-gradient(180deg,hsl(230_30%_22%),hsl(230_35%_9%))] p-3 pb-10 pt-8 text-ink">
                    <p aria-hidden="true" className="text-center font-app text-3xl font-medium tabular-nums text-white">
                      {g.now.time}
                    </p>
                    <div className="mt-5">
                      <Notice title={g.now.title} body={g.now.body} time={g.now.time} />
                    </div>
                  </div>
                </li>
              </ol>
            </m.div>
          </AnimatePresence>

          <p className="mt-5 flex flex-wrap items-center gap-x-3 gap-y-2 text-sm text-muted-foreground">
            <Status state="building" /> Any goal in your own words: Saekhi Horizon drafts its road, sizes it to your week, and reshapes it with you each Sunday.
          </p>
        </Reveal>

        <PathBlock />
        <LessonBlock />
        <AtlasBlock />

        <div className="mt-24 grid items-center gap-10 lg:mt-32 lg:grid-cols-[1fr_1.35fr] lg:gap-16">
          <Reveal>
            <p className="eyebrow">Remember it</p>
            <h3 className="mt-4 font-display text-3xl font-bold leading-tight md:text-5xl">
              What you learn stays learned.
            </h3>
            <p className="lede mt-5">
              Studied once, most of a topic is gone within days. Saekhi brings each thing back just before you'd forget
              it, a little further apart each time, so a few minutes now does what a night of cramming can't.
            </p>
            <ul className="mt-6 space-y-2.5 text-sm">
              <li className="flex items-center gap-3">
                <span aria-hidden="true" className="h-[3px] w-8 rounded-full bg-primary-bright" /> Brought back by
                Saekhi
              </li>
              <li className="flex items-center gap-3 text-muted-foreground">
                <span aria-hidden="true" className="h-[2px] w-8 rounded-full bg-muted-foreground/55" /> Studied once
              </li>
            </ul>
          </Reveal>
          <Reveal delay={120} className="card p-5 md:p-7">
            <RecallChart />
            <p className="mt-3 text-xs leading-relaxed text-muted-foreground">
              An illustration of how spaced recall works, not a measurement of Saekhi.
              <Ref n={10} />
            </p>
          </Reveal>
        </div>

        <Reveal className="mt-24 lg:mt-32">
          <p className="eyebrow">Why it works</p>
          <h3 className="mt-4 max-w-3xl font-display text-3xl font-bold leading-tight md:text-5xl">
            Built on what's known to help students do well.
          </h3>
        </Reveal>
        <ul className="mt-10 grid gap-4 md:grid-cols-3">
          {WHY.map((w, i) => (
            <Reveal as="li" key={w.title} delay={i * 90} className="card flex flex-col p-7">
              <p className="font-display text-6xl font-extrabold tracking-tight text-gradient">
                <CountUp to={w.n} />
              </p>
              <p className="text-sm font-semibold uppercase tracking-[0.14em] text-muted-foreground">{w.unit}</p>
              <h4 className="mt-6 font-display text-2xl font-bold">{w.title}</h4>
              <p className="mt-2 leading-relaxed text-muted-foreground">
                {w.body}
                <Ref n={w.ref} />
              </p>
              <p className="mt-auto flex items-start gap-2 pt-6 font-semibold text-primary-bright">
                <Check className="mt-1 h-4 w-4 shrink-0" strokeWidth={2.6} aria-hidden="true" />
                {w.saekhi}
              </p>
            </Reveal>
          ))}
        </ul>
        <Reveal className="mt-10">
          <p className="max-w-3xl text-muted-foreground">
            No app can promise you a grade, and Saekhi doesn't. It builds the habits research ties to doing well into
            your day, on the days you'd never manage them yourself.
          </p>
        </Reveal>
      </div>
    </section>
  );
}
