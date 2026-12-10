import { useMemo, useState, type CSSProperties } from "react";
import { AnimatePresence, m, useReducedMotion } from "framer-motion";
import { Choice } from "@/components/site/Choice";
import { KIND, Plate, fill } from "@/components/site/Plate";
import { SectionHead } from "@/components/site/Section";
import { Status } from "@/components/ui/badge";
import { planDay, type Block, type DayInputs } from "@/lib/plan";

type Question = { key: keyof DayInputs; label: string; options: { value: string; label: string }[] };

const QUESTIONS: Question[] = [
  { key: "routine", label: "You study", options: [{ value: "30", label: "30 min" }, { value: "60", label: "1 hour" }, { value: "90", label: "1½ hours" }] },
  { key: "sleep", label: "Last night", options: [{ value: "full", label: "8 hours" }, { value: "short", label: "5 hours" }] },
  { key: "screens", label: "Screens today", options: [{ value: "light", label: "2 hours" }, { value: "heavy", label: "5 hours" }] },
  { key: "steps", label: "Steps by 3 pm", options: [{ value: "moving", label: "6,000" }, { value: "still", label: "1,200" }] },
  { key: "evening", label: "Yesterday felt", options: [{ value: "good", label: "Good" }, { value: "low", label: "Low" }] },
  { key: "exam", label: "Your exam", options: [{ value: "far", label: "In 2 months" }, { value: "near", label: "In 10 days" }] },
];

/** How Saekhi is careful, each a rule in the code (ADR-0103, 0138, 0141, 0073). */
const CAREFUL = [
  { title: "Quiet at night", body: "Nothing is planned between your bedtime and when you wake, and after a short night quiet starts half an hour before bed." },
  { title: "No nudge you didn't ask for", body: "If you never said when you study, Saekhi never nudges you to." },
  { title: "Nudges that listen", body: "They start rare, grow only when you act on them, and a kind you keep ignoring stops." },
  { title: "Every signal starts off", body: "Sleep, steps, screen time, which apps: each only after your yes, and each can be turned off." },
  { title: "Read, used, not kept", body: "Sleep from Health Connect, steps and apps are read on your phone to plan the day, and not kept. Your day, which we're building now, would show an AI app you connect only what they changed." },
  { title: "It checks itself", body: "From your own reviews it finds out whether short nights cost your recall, and says so only with enough evidence." },
];

/**
 * Which kind each block of the evening is, coloured as the app colours its
 * Today (crates/core/src/design/paper.rs, fill_of): a task due today is a
 * deadline, reviews and learning are study, a walk is exercise. A rest or a
 * break has no fill in the app; here it lies on the sunk paper, as an open
 * slot does on the home page.
 */
function kindOf(b: Block): { style: CSSProperties; word: string } {
  if (b.kind === "walk") return { style: fill("exercise"), word: KIND.exercise.word };
  if (b.kind === "work") {
    const k = b.sub === "Due today" ? "deadline" : "study";
    return { style: fill(k), word: KIND[k].word };
  }
  return {
    style: { ["--f" as string]: "var(--surface-2)", ["--fi" as string]: "var(--muted-foreground)" } as CSSProperties,
    word: b.kind === "rest" ? "Rest" : "Break",
  };
}

/** Tonight's plan as the app's Today draws a day: a sheet, each block a row on its kind's fill. */
function Tonight({ d }: { d: DayInputs }) {
  const plan = useMemo(() => planDay(d), [d]);
  const head = plan.reasons.length ? plan.reasons : [`A full evening: about ${plan.minutes} minutes.`];
  // Under reduced motion a row only fades in and out; nothing slides.
  const dx = useReducedMotion() ? 0 : 16;
  return (
    <div className="today tonight">
      <div className="th">
        <span className="dname">Tonight</span>
        <span className="by">Thursday</span>
      </div>
      <div className="said" aria-live="polite">
        {head.map((r) => (
          <div key={r}>{r}</div>
        ))}
        {/* A row can come or go while the line above stays the same, so a
            screen reader hears the plan itself change too. */}
        <span className="sr-only">Tonight: {plan.blocks.map((b) => b.title).join(", ")}.</span>
      </div>
      <ol className="rows" aria-label="Tonight's plan">
        <AnimatePresence initial={false} mode="popLayout">
          {plan.blocks.map((b) => {
            const k = kindOf(b);
            return (
              <m.li
                key={b.title}
                layout
                initial={{ opacity: 0, x: dx }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -dx, transition: { duration: 0.18 } }}
                transition={{ type: "spring", stiffness: 420, damping: 34 }}
                className="row"
                style={k.style}
              >
                <span className="t">
                  {b.at}
                  <span className="kw">{k.word}</span>
                </span>
                <span className="tx">
                  <b>{b.title}</b>
                  <span className="sub">
                    {b.sub} &middot; <span className="whitespace-nowrap">{b.minutes} min</span>
                  </span>
                </span>
              </m.li>
            );
          })}
        </AnimatePresence>
      </ol>
      <div className="rules">
        <div>{plan.nudge}</div>
        <div>{plan.quiet}</div>
      </div>
    </div>
  );
}

/**
 * "It plans around your life" (the owner, 30 Oct 2026: show how Saekhi plans
 * the day by the reader's routine and how mindful it is). Set the evening's
 * facts and tonight's plan re-plans by the engine's own rules (lib/plan.ts);
 * then the rules that keep it careful. Since 10 Dec 2026 in Plates: each
 * question a Choice between hairlines, the plan a sheet of rows on their
 * kinds' fills hung on sky (planning's fill on the home page), and the rules
 * as the home page's questions and answers (.qa).
 */
export function Rhythm() {
  const [d, setD] = useState<DayInputs>({ routine: 60, sleep: "full", screens: "light", steps: "moving", evening: "good", exam: "far" });
  const set = (key: keyof DayInputs, v: string) => setD((x) => ({ ...x, [key]: key === "routine" ? Number(v) : v }) as DayInputs);

  return (
    <section id="rhythm" className="lazy-section after" aria-labelledby="rhythm-title">
      <div className="container">
        <SectionHead
          id="rhythm-title"
          title="Your day, planned around how you are."
          lede="If you let it, Saekhi notices how you slept, how long you've been on screens, how much you've moved and how yesterday felt, and plans your evening around it. Try it."
        />

        <div className="mt-[clamp(40px,6vw,72px)] grid items-start gap-12 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)] lg:gap-[clamp(48px,6vw,96px)]">
          <div>
            <div className="questions">
              {QUESTIONS.map((q) => (
                <div key={q.key}>
                  <span>{q.label}</span>
                  <Choice label={q.label} options={q.options} value={String(d[q.key])} onChange={(v) => set(q.key, v)} />
                </div>
              ))}
            </div>
            <p className="mt-5 max-w-[34rem] text-[15px] text-muted-foreground">
              Sleep, screens and steps are each off until you turn them on, and none of them leaves your phone. How the day felt is your own tap, kept with your notes.
            </p>
          </div>

          <Plate on="sky" className="drawn tonight-plate" drawn={<Tonight d={d} />}>
            An illustration, by the rules Saekhi's engine follows. Your own plan is worked out on your phone, from your own day. <Status end />
          </Plate>
        </div>

        <h3 className="careful-head mt-[clamp(72px,10vw,128px)]">Careful, by design</h3>
        <dl className="qa !mt-6">
          {CAREFUL.map((c) => (
            <div key={c.title}>
              <dt>{c.title}</dt>
              <dd>{c.body}</dd>
            </div>
          ))}
        </dl>
      </div>
    </section>
  );
}
