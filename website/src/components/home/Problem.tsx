import { BellRing, BookOpen, Brain, CalendarClock, Camera, Globe, Image, Inbox, Mail, MessageCircle, MessageSquareText, RotateCcw, Route, School } from "lucide-react";
import { Reveal } from "@/components/site/Reveal";
import { Ref, SectionHead } from "@/components/site/Section";
import { EverywhereScene, JuggleScene, NightScene } from "@/components/site/Scenes";
import { CountUp } from "@/components/site/CountUp";
import { ChaosToPlan } from "@/components/site/ChaosToPlan";
import { LOAD } from "@/content/home";

/** Everything Saekhi does for the reader, each one working in the beta today (the owner, 30 Oct 2026: the old line "shows the limited scope but we do way too much"). */
const DOES = [
  { icon: Inbox, verb: "Catches", what: "anything, from any app, in one tap" },
  { icon: CalendarClock, verb: "Plans", what: "your day around your routine" },
  { icon: Route, verb: "Lays the road", what: "to your exam, job or skill" },
  { icon: BookOpen, verb: "Teaches", what: "each step, with an everyday example" },
  { icon: BellRing, verb: "Reminds", what: "at the moment it matters" },
  { icon: Brain, verb: "Remembers", what: "and brings it back before you forget" },
  { icon: MessageSquareText, verb: "Answers", what: "questions about what you kept" },
  { icon: RotateCcw, verb: "Gets you back", what: "when the week falls apart" },
];

const SOURCES = [
  { icon: MessageCircle, text: "Class WhatsApp groups", tone: "text-chaos-mint", r: "-6deg" },
  { icon: Mail, text: "Placement cell emails", tone: "text-chaos-coral", r: "4deg" },
  { icon: Globe, text: "The college portal", tone: "text-chaos-violet", r: "-2deg" },
  { icon: Camera, text: "A photo of a notice", tone: "text-chaos-amber", r: "5deg" },
  { icon: Image, text: "Forwarded screenshots", tone: "text-chaos-sky", r: "-4deg" },
  { icon: School, text: "What the professor said", tone: "text-chaos-rose", r: "3deg" },
];

/**
 * Why goals slip: the problem, in the owner's three parts, always in this
 * order; then what the research says students are up against (it isn't you,
 * it's the load), and the gap - answered by the chaos-to-plan show that used
 * to be the hero (the owner, 30 Oct 2026: "help user through unorganised life
 * by planning"). Every number is sourced at the foot of the page.
 */
export function Problem() {
  return (
    <section id="problem" className="lazy-section section overflow-x-clip" aria-labelledby="problem-title">
      <div className="container">
        <SectionHead
          eyebrow="Why goals slip"
          title={<span id="problem-title">Goals don't slip for want of a plan. They slip in a messy week.</span>}
        />

        <div className="mt-14 grid gap-4 lg:grid-cols-3">
          <Reveal className="card relative overflow-hidden p-7 md:p-9 lg:col-span-2">
            <div className="flex h-full flex-col gap-8">
              <div className="grid gap-6 md:grid-cols-[1fr_240px] md:items-center">
                <div>
                  <h3 className="text-2xl font-bold md:text-3xl">Plans change under you.</h3>
                  <p className="mt-3 max-w-xl leading-relaxed text-muted-foreground">
                    In placement week at IIT Bombay, the evening interview slot officially ends at 1 a.m. One student was still
                    waiting for an update at 2, with a report time of 8.
                    <Ref n={1} />
                  </p>
                </div>
                <NightScene className="mx-auto w-full max-w-[260px]" />
              </div>
              <ol aria-hidden="true" className="mt-auto grid gap-2 font-app text-sm md:grid-cols-3">
                {[
                  ["Evening slot ends", "1:00 am", "text-foreground"],
                  ["Still waiting for an update", "2:00 am", "text-chaos-coral"],
                  ["Report time", "8:00 am", "text-chaos-amber"],
                ].map(([what, when, tone]) => (
                  <li key={what} className="flex items-center justify-between gap-4 rounded-xl border bg-surface-2 px-4 py-3 md:flex-col md:items-start md:gap-1">
                    <span className="text-muted-foreground">{what}</span>
                    <b className={`font-display text-lg tabular-nums md:text-3xl ${tone}`}>{when}</b>
                  </li>
                ))}
              </ol>
            </div>
          </Reveal>

          <Reveal delay={100} className="card relative overflow-hidden p-7 md:p-9">
            <h3 className="text-2xl font-bold">What you need is everywhere.</h3>
            <p className="mt-3 leading-relaxed text-muted-foreground">
              No single place has your week. You hold it together in your head.
            </p>
            <EverywhereScene className="mx-auto mt-4 w-full max-w-[280px]" />
            <ul className="mt-4 flex flex-wrap gap-2">
              {SOURCES.map(({ icon: Icon, text, tone, r }) => (
                <li
                  key={text}
                  className="flex items-center gap-1.5 rounded-full border bg-surface-2 px-3 py-1.5 text-[13px]"
                  style={{ transform: `rotate(${r})` }}
                >
                  <Icon className={`h-3.5 w-3.5 ${tone}`} aria-hidden="true" />
                  {text}
                </li>
              ))}
            </ul>
          </Reveal>

          <Reveal className="card p-7 md:p-9 lg:col-span-3">
            <div className="grid gap-8 md:grid-cols-[1.1fr_1fr] md:items-center">
              <div>
                <h3 className="text-2xl font-bold md:text-3xl">More on your plate than anyone can digest.</h3>
                <p className="mt-3 max-w-md leading-relaxed text-muted-foreground">
                  Classes, deadlines, exam prep, placements and everything else, all at once.
                </p>
                <div className="mt-8 grid grid-cols-2 gap-6">
                  <div>
                    <p className="whitespace-nowrap font-display text-4xl font-bold tracking-tight text-gradient md:text-6xl">about 4</p>
                    <p className="mt-1 text-sm text-muted-foreground">
                      things a mind can hold at once
                      <Ref n={2} />
                    </p>
                  </div>
                  <div>
                    <p className="font-display text-4xl font-bold tracking-tight text-gradient md:text-6xl">40%</p>
                    <p className="mt-1 text-sm text-muted-foreground">
                      of Gen Z feel stressed or anxious all or most of the time
                      <Ref n={3} />
                    </p>
                  </div>
                </div>
              </div>
              <JuggleScene className="mx-auto w-full max-w-[380px]" />
            </div>
          </Reveal>
        </div>

        <Reveal className="mt-16">
          <p className="eyebrow">It isn't you. It's the load.</p>
        </Reveal>
        <ul className="mt-5 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {LOAD.map((l, i) => (
            <Reveal as="li" key={l.ref} delay={i * 70} className="rounded-2xl border bg-surface-2/60 p-5">
              <p className="whitespace-nowrap font-display text-4xl font-bold tracking-tight text-gradient">
                {typeof l.value === "number" ? <CountUp to={l.value} prefix={l.prefix} suffix={l.suffix} /> : l.value}
              </p>
              <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
                {l.label}
                <Ref n={l.ref} />
              </p>
            </Reveal>
          ))}
        </ul>

        <div className="mt-20 grid items-center gap-10 lg:mt-28 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1fr)] lg:gap-16">
          <div>
            <Reveal>
              <p className="font-display text-3xl font-bold leading-tight tracking-tight md:text-5xl">
                Roadmaps don't know your week. Planners wait to be filled in. Chatbots wait to be asked.{" "}
                <span className="text-gradient">Saekhi does all of it, every day, until you get there.</span>
              </p>
              <p className="lede mt-6 max-w-xl">
                From the first message of the morning to the last review at night: the work of a planner, a reminder app, a
                notes app and a study app, done for you, in one place.
              </p>
            </Reveal>
            <ul className="mt-8 grid grid-cols-2 gap-2.5">
              {DOES.map((d, i) => (
                <Reveal
                  as="li"
                  key={d.verb}
                  delay={i * 60}
                  className="flex items-start gap-3 rounded-2xl border bg-surface/70 px-3.5 py-3 sm:px-4"
                >
                  <span className="grid h-8 w-8 shrink-0 place-items-center rounded-lg bg-primary/10 text-primary-bright">
                    <d.icon className="h-4 w-4" aria-hidden="true" />
                  </span>
                  <span className="min-w-0">
                    <span className="block text-sm font-semibold leading-tight">{d.verb}</span>
                    <span className="mt-0.5 block text-[13px] leading-snug text-muted-foreground">{d.what}</span>
                  </span>
                </Reveal>
              ))}
            </ul>
          </div>
          <ChaosToPlan />
        </div>

      </div>
    </section>
  );
}
