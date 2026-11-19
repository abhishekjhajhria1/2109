import { useState } from "react";
import { LazyMotion } from "framer-motion";
import { ArrowRight, Check, CircleDashed, Cpu, Layers, Lock, MessageSquareQuote, Repeat, ScrollText, Sigma } from "lucide-react";
import { Page } from "@/components/site/Page";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { CountUp } from "@/components/site/CountUp";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Lens } from "@/components/site/Lens";
import { Status } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { SHELVES, type Roadmap } from "@/content/roadmaps.gen";
import { TwoWays } from "@/components/work/TwoWays";
import {
  ALSO,
  BUILT,
  BUILT_BUILDING,
  CARD_COUNT,
  CORE_TESTS,
  LOAD,
  FOR_ENGINEERS,
  FOR_MANAGERS,
  ROADMAP_COUNT,
  STEP_COUNT,
} from "@/content/work";

const loadMotion = () => import("@/lib/motion-features").then((r) => r.default);

/**
 * saekhi.com/work - for engineers and managers (the owner, 19 Nov 2026: "Make
 * the website looks as if it's gold mine for engineers and managers"). The
 * page is rich by being full of things that are real: why a working day
 * needs help, from the research (Load); one Tuesday played without Saekhi and
 * with it (TwoWays, asked for the same day: "explain more what we do and how
 * important we are for our user"); the rest of the day; every roadmap for their field with its
 * steps and questions counted from content/, and how the thing is built.
 * Nothing on it is promised past the beta; what is not built says Next.
 */
export default function Work() {
  return (
    <LazyMotion features={loadMotion} strict>
      <Page
        eyebrow="For engineers and managers"
        title={
          <>
            Your workday, handled. <span className="text-gradient">Your field, mapped.</span>
          </>
        }
        lede={
          <>
            Saekhi takes care of the day around your meetings, and lays out {ROADMAP_COUNT} roadmaps, from system design to the
            balance sheet, that bring each step back just before you'd forget it.
          </>
        }
      >
        <Numbers />
        <Load />
        <TwoWays />
        <Also />
        <Roadmaps />
        <Built />
        <Cta />
      </Page>
    </LazyMotion>
  );
}

function Numbers() {
  const items: [number | string, string][] = [
    [ROADMAP_COUNT, "roadmaps for engineers and managers"],
    [STEP_COUNT, "steps, in the order they build on each other"],
    [CARD_COUNT, "questions that come back before you forget"],
    [0, "ads, trackers or analytics"],
  ];
  return (
    <section aria-label="By the numbers" className="-mt-4 pb-6 md:-mt-8">
      <div className="container">
        <Reveal as="div" className="card grid grid-cols-2 divide-border md:grid-cols-4 md:divide-x">
          {items.map(([n, label], i) => (
            <div key={label} className={cn("p-5 md:p-7", i < 2 && "border-b md:border-b-0", i % 2 === 0 && "border-r md:border-r-0")}>
              <p className="font-display text-[2.4rem] leading-none tabular-nums text-primary md:text-[3.1rem]">
                {typeof n === "number" ? <CountUp to={n} /> : n}
              </p>
              <p className="mt-2 text-sm leading-snug text-muted-foreground">{label}</p>
            </div>
          ))}
        </Reveal>
      </div>
    </section>
  );
}

function Load() {
  return (
    <section id="load" className="section" aria-labelledby="load-title">
      <div className="container">
        <SectionHead
          eyebrow="Why it matters"
          title={
            <span id="load-title">
              It isn't you. <span className="text-gradient">It's the load.</span>
            </span>
          }
          lede="A working day asks a head to be a calendar, an inbox, a to-do list and a memory, all at once, while doing the actual work. Saekhi takes the first four."
        />
        <ul className="mt-12 grid gap-4 lg:grid-cols-3">
          {LOAD.map((l, i) => (
            <Reveal as="li" key={l.value} delay={i * 80} className="card flex flex-col p-6 md:p-7">
              <p className="font-display text-[2.6rem] leading-none tabular-nums text-primary md:text-[3rem]">{l.value}</p>
              <p className="mt-3 text-[1.02rem] leading-relaxed">{l.label}</p>
              <p className="mt-5 flex gap-2.5 border-t pt-4 text-[0.97rem] font-medium leading-snug">
                <Check className="mt-0.5 h-4 w-4 shrink-0 text-live" aria-hidden="true" />
                {l.answer}
              </p>
              <p className="mt-auto pt-5 text-xs leading-relaxed text-muted-foreground">
                {l.source}{" "}
                <a href={l.href} className="text-indigo underline decoration-indigo/40 underline-offset-2" rel="noopener">
                  {l.site}
                </a>
              </p>
            </Reveal>
          ))}
        </ul>
      </div>
    </section>
  );
}

function Also() {
  return (
    <section id="also" className="section pt-0" aria-labelledby="also-title">
      <div className="container">
        <h2 id="also-title" className="text-[1.6rem] leading-tight">
          And the rest of the day
        </h2>
        <ul className="mt-6 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
          {ALSO.map((d, i) => (
            <Reveal
              as="li"
              key={d.id}
              delay={(i % 4) * 60}
              className={cn("card flex flex-col p-6", d.state === "next" && "border-dashed bg-transparent shadow-none")}
            >
              <Status state={d.state} className="self-start" />
              <h3 className="mt-4 text-[1.15rem] font-semibold leading-snug">{d.title}</h3>
              {d.says && (
                <p className="mt-3 flex gap-2 rounded-2xl bg-surface-2/70 px-3 py-2 text-sm leading-snug">
                  <MessageSquareQuote className="mt-0.5 h-4 w-4 shrink-0 text-primary" aria-hidden="true" />
                  <span>&ldquo;{d.says}&rdquo;</span>
                </p>
              )}
              <p className="mt-3 text-sm leading-relaxed text-muted-foreground">{d.body}</p>
            </Reveal>
          ))}
        </ul>
      </div>
    </section>
  );
}

type Who = "all" | "engineers" | "managers";
const WHO: { id: Who; label: string; n: number }[] = [
  { id: "all", label: "All", n: ROADMAP_COUNT },
  { id: "engineers", label: "Engineers", n: FOR_ENGINEERS },
  { id: "managers", label: "Managers", n: FOR_MANAGERS },
];

/** A phone shows the first few of a shelf and folds the rest; a wider screen shows them all. */
const FIRST = 3;

function Roadmaps() {
  const [who, setWho] = useState<Who>("all");
  const keep = (p: Roadmap) => who === "all" || (who === "engineers" ? p.engineers : p.managers);
  const shelves = SHELVES.map((s) => ({ ...s, paths: s.paths.filter(keep) })).filter((s) => s.paths.length > 0);

  return (
    <section id="roadmaps" className="section overflow-x-clip" aria-labelledby="roadmaps-title">
      <div className="container relative isolate">
        <div aria-hidden="true" className="pool pool-dusk -right-16 -top-10 h-80 w-[26rem]" />
        <div aria-hidden="true" className="pool pool-sun -left-24 top-[40%] h-96 w-96" />
        <SectionHead
          eyebrow="The roadmaps"
          title={
            <span id="roadmaps-title">
              <span className="text-primary">{ROADMAP_COUNT}</span> roads through your field, step by step.
            </span>
          }
          lede="Each one is a map of what stands on what, a lesson for the steps that have one, and questions Saekhi brings back just before you'd forget. Follow several at once: what they share, you learn once."
        />

        <div
          role="tablist"
          aria-label="Show roadmaps for"
          className="liquid glint relative mt-10 flex w-fit max-w-full flex-wrap gap-1 rounded-full p-1"
        >
          <Lens index={WHO.findIndex((w) => w.id === who)} />
          {WHO.map((w) => (
            <button
              key={w.id}
              type="button"
              role="tab"
              aria-selected={w.id === who}
              aria-controls="roadmap-shelves"
              data-lens-item=""
              onClick={() => setWho(w.id)}
              className={cn(
                "relative z-10 inline-flex min-h-11 items-center gap-2 rounded-full px-4 py-2 text-sm font-medium transition-colors duration-300",
                w.id === who ? "text-foreground" : "text-muted-foreground hover:text-foreground",
              )}
            >
              {w.label}
              <span className="tabular-nums text-xs opacity-70">{w.n}</span>
            </button>
          ))}
        </div>

        <div id="roadmap-shelves" role="tabpanel" className="mt-10 space-y-14">
          {shelves.map((s) => (
            <div key={s.id}>
              <div className="flex flex-wrap items-baseline justify-between gap-x-6 gap-y-1 border-b pb-3">
                <h3 className="text-[1.6rem] leading-tight">
                  {s.title} <span className="align-middle text-sm tabular-nums text-muted-foreground">{s.paths.length}</span>
                </h3>
                <p className="text-sm text-muted-foreground">{s.line}</p>
              </div>
              <ul className="mt-5 grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
                {s.paths.map((p, i) => (
                  <Path key={p.id} p={p} fold={i >= FIRST} />
                ))}
              </ul>
              {s.paths.length > FIRST && (
                <details className="group mt-3 sm:hidden [&_summary::-webkit-details-marker]:hidden">
                  <summary className="cursor-pointer list-none text-sm font-semibold text-primary">
                    <span className="group-open:hidden">{s.paths.length - FIRST} more</span>
                    <span className="hidden group-open:inline">Fewer</span>
                  </summary>
                  <ul className="mt-3 grid gap-3">
                    {s.paths.slice(FIRST).map((p) => (
                      <Path key={p.id} p={p} />
                    ))}
                  </ul>
                </details>
              )}
            </div>
          ))}
        </div>
        <p className="mt-12 text-center text-sm text-muted-foreground">
          Counted from the roadmaps the beta downloads. Exams, medicine, UPSC and the polymath shelves bring the whole library to
          83.
        </p>
      </div>
    </section>
  );
}

const cap = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);

function Path({ p, fold }: { p: Roadmap; fold?: boolean }) {
  return (
    <li className={cn("frost flex flex-col rounded-[1.25rem] p-5", fold && "hidden sm:flex")}>
      <div className="flex items-start justify-between gap-3">
        <h4 className="text-[1.05rem] font-semibold leading-snug">{p.name}</h4>
        <span className="shrink-0 rounded-full border px-2 py-0.5 text-[0.7rem] font-semibold tabular-nums text-muted-foreground">
          {p.steps} steps
        </span>
      </div>
      <p className="mt-1.5 text-sm leading-snug text-muted-foreground">{cap(p.blurb)}.</p>
      <p className="mt-4 text-[0.7rem] font-semibold uppercase tracking-[0.1em] text-muted-foreground">Starts with</p>
      <ol className="mt-1.5 flex flex-wrap items-center gap-x-1.5 gap-y-1 text-[0.8rem] leading-snug">
        {p.sample.map((t, i) => (
          <li key={t} className="flex items-center gap-1.5">
            {i > 0 && <ArrowRight className="h-3 w-3 shrink-0 text-muted-foreground/70" aria-hidden="true" />}
            <span className="rounded-md bg-surface-2/80 px-1.5 py-0.5">{t}</span>
          </li>
        ))}
      </ol>
      <p className="mt-auto pt-4 text-xs tabular-nums text-muted-foreground">{p.cards} questions</p>
    </li>
  );
}

const BUILT_ICONS = [Cpu, ScrollText, Repeat, Sigma, Lock, Layers];

function Built() {
  return (
    <section id="built" className="section" aria-labelledby="built-title">
      <div className="container">
        <div className="band-ink relative isolate overflow-hidden rounded-[2rem] px-5 py-16 sm:px-10 md:rounded-[2.5rem] md:px-14 md:py-24">
          <div
            aria-hidden="true"
            className="absolute inset-0 -z-10 bg-[radial-gradient(60%_40%_at_50%_0%,hsl(232_70%_30%/0.7),transparent_70%),radial-gradient(50%_35%_at_50%_100%,hsl(256_70%_60%/0.3),transparent_70%)]"
          />
          <Reveal className="mx-auto max-w-3xl text-center">
            <p className="eyebrow">Under the hood</p>
            <h2 id="built-title" className="h-section mt-4">
              Built the way <span className="text-gradient">you'd build it.</span>
            </h2>
            <p className="lede mt-5">
              For the engineers reading this: what's actually in it. {CORE_TESTS.count} tests on the core, green on {CORE_TESTS.on}.
            </p>
          </Reveal>
          <ul className="mt-14 grid gap-4 md:grid-cols-2 lg:grid-cols-3">
            {BUILT.map((b, i) => {
              const I = BUILT_ICONS[i % BUILT_ICONS.length];
              return (
                <Reveal as="li" key={b.title} delay={(i % 3) * 80} className="frost rounded-[1.6rem] p-6 md:p-7">
                  <I className="h-5 w-5 text-primary-bright" aria-hidden="true" />
                  <h3 className="mt-4 text-[1.3rem] font-medium leading-snug">{b.title}</h3>
                  <p className="mt-2 text-[0.95rem] leading-relaxed text-muted-foreground">{b.body}</p>
                </Reveal>
              );
            })}
          </ul>
          <Reveal className="liquid mt-10 rounded-[1.75rem] p-6 md:p-8">
            <div className="flex flex-wrap items-center gap-3">
              <HorizonMark className="h-5 w-5 text-coming" />
              <Status state="building" />
            </div>
            <ul className="mt-5 space-y-3">
              {BUILT_BUILDING.map((t) => (
                <li key={t} className="flex gap-3 text-[0.97rem] leading-relaxed">
                  <CircleDashed className="mt-1 h-4 w-4 shrink-0 text-coming" aria-hidden="true" />
                  {t}
                </li>
              ))}
            </ul>
          </Reveal>
        </div>
      </div>
    </section>
  );
}

function Cta() {
  return (
    <section className="section pt-0" aria-label="Join">
      <div className="container">
        <Reveal className="card mx-auto flex max-w-3xl flex-col items-center gap-6 p-8 text-center md:p-12">
          <p className="h-section text-[2rem] md:text-[2.6rem]">Less on your mind. More in it.</p>
          <ul className="flex flex-wrap justify-center gap-x-6 gap-y-2 text-sm text-muted-foreground">
            {["Android 13 or newer", "Free during the beta", "No account needed"].map((t) => (
              <li key={t} className="flex items-center gap-1.5">
                <Check className="h-4 w-4 text-live" aria-hidden="true" />
                {t}
              </li>
            ))}
          </ul>
          <div className="flex flex-wrap justify-center gap-3">
            <Button href="/#join" size="lg" arrow>
              Join the waitlist
            </Button>
            <Button href="/guide" variant="ghost" size="lg">
              Everything Saekhi does
            </Button>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
