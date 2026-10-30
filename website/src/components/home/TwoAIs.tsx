import { ArrowRight, ShieldCheck, Smartphone } from "lucide-react";
import { Status } from "@/components/ui/badge";
import { CloudPreview } from "@/components/home/CloudPreview";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";

/*
 * How Saekhi thinks (the owner, 30 Oct 2026: "along with the ai on device we
 * will have an ai hosted too for providing users with answers related to users
 * query and redesign roadmap as per users need and routine"). Two AIs and one
 * engine, each said as it is:
 * - On the phone, Live: ML Kit text recognition and document scanning,
 *   on-device speech where the phone has it (Hearing.kt), dates and tasks found
 *   by the core (ADR-0111, ADR-0116), the day planned by the core's rules
 *   (ADR-0103, 0138, 0141), recall paced by FSRS and the reader's own record,
 *   and Ask answered from the reader's own things with no model (ADR-0129).
 * - Saekhi Horizon, in the cloud (named by the owner, 30 Oct 2026), Building now (the owner, 30 Oct 2026: "we are developing
 *   it now"): not in the app yet; it gets a brief, never the notes (ADR-0030,
 *   I-33). CloudPreview carries it alone - what it does and the design
 *   playing on a phone, said to be a preview.
 * (The reader's-own-key card was taken off on 30 Oct 2026 at the owner's
 * word, "remove the bring your own ai key tile"; the feature stays in the
 * guide's list.)
 * And the rule under all three: an AI only proposes; the core decides and can
 * say why, and nothing a model returns is kept without a yes (I-31,
 * dec-core-decides-ai-words).
 */

/** What the AI on the phone does today. Saekhi Horizon, the other half, is
 *  CloudPreview, right under it: one card each, said once (the owner, 30 Oct
 *  2026, of a Horizon card above the preview: "These two cards are talking
 *  bout same thing"). */
const PHONE = [
  "Reads the words in a screenshot, a photo or a scanned page",
  "Turns what you say into words, on the phone where it can",
  "Finds the dates, times and places in what you keep",
  "Turns “remind me to call Mum at 6” into a task",
  "Plans today around your routine and how you are",
  "Learns how fast you forget, and brings each thing back just in time",
  "Answers questions about what you kept, from your own notes",
  "Free, with no account",
];

const FLOW = [
  { k: "You", v: "say what you want, or just live your day" },
  { k: "An AI", v: "reads it, hears it, understands it" },
  { k: "The engine", v: "orders, schedules and plans it" },
  { k: "Saekhi", v: "tells you what's next, and why" },
];

/** Sentences the core writes, word for word (session.rs, day.rs). */
const WHYS = [
  "Mostly GRE Quant today: its exam is 38 days out, and GMAT Focus has no date.",
  "A short night, so a lighter day: 36 minutes of study.",
  "Integers next: 38 concepts stand on it.",
];

export function TwoAIs() {
  return (
    <section id="ai" className="lazy-section band-ink section overflow-x-clip border-y" aria-labelledby="ai-title">
      <div className="container">
        <SectionHead
          eyebrow="How it thinks"
          title={
            <span id="ai-title">
              An AI on your phone. Horizon in the cloud, <span className="accent-word text-primary-bright">when you want it.</span>
            </span>
          }
          lede="The one on your phone works today: it reads, listens and learns your rhythm, offline. Saekhi Horizon, in the cloud, is what we're building now: it looks further ahead, answering your questions and reshaping your road around your goal and your week. Neither decides alone."
        />

        <Reveal className="mt-14 rounded-[2rem] border bg-surface/70 p-6 md:p-12">
          <div className="flex flex-wrap items-start justify-between gap-4">
            <div className="flex items-center gap-4">
              <span className="grid h-12 w-12 shrink-0 place-items-center rounded-xl bg-primary-bright/15 text-primary-bright">
                <Smartphone className="h-5 w-5" aria-hidden="true" />
              </span>
              <div>
                <h3 className="font-display text-2xl font-bold md:text-3xl">On your phone</h3>
                <p className="mt-0.5 text-sm text-muted-foreground">Always on. Works offline. Never leaves the phone.</p>
              </div>
            </div>
            <Status />
          </div>
          <ul className="mt-8 grid gap-x-10 gap-y-3.5 md:grid-cols-2">
            {PHONE.map((t) => (
              <li key={t} className="flex gap-3 text-[15px] leading-snug">
                <span aria-hidden="true" className="mt-[7px] h-1.5 w-1.5 shrink-0 rounded-full bg-primary-bright" />
                {t}
              </li>
            ))}
          </ul>
        </Reveal>

        <CloudPreview />

        <div className="mt-20 grid items-center gap-12 lg:mt-28 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)] lg:gap-20">
          <Reveal>
            <p className="eyebrow">The AI understands. The engine decides.</p>
            <h3 className="mt-4 font-display text-3xl font-bold leading-tight md:text-5xl">Every step comes with its reason.</h3>
            <p className="lede mt-5">
              An AI is good at understanding you and bad at being sure. So in Saekhi an AI only ever suggests. One engine, on
              your phone, decides what comes next, and can always tell you why, in a sentence your own record proves.
            </p>
            <p className="mt-6 flex items-start gap-3 rounded-2xl border bg-surface/60 p-4 text-sm leading-relaxed">
              <ShieldCheck className="mt-0.5 h-5 w-5 shrink-0 text-live" aria-hidden="true" />
              <span>
                <b className="font-semibold">Nothing an AI says is kept until you say yes.</b>{" "}
                <span className="text-muted-foreground">And nothing you kept leaves the phone unless you send it.</span>
              </span>
            </p>
          </Reveal>

          <Reveal delay={100}>
            <ol className="relative space-y-3">
              {FLOW.map((f, i) => (
                <li key={f.k} className="relative flex items-center gap-4 rounded-2xl border bg-surface/60 px-5 py-4" style={{ ["--d" as string]: `${i * 260}ms` }}>
                  <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full bg-primary-bright text-sm font-bold text-background tabular-nums">
                    {i + 1}
                  </span>
                  <span className="min-w-0">
                    <span className="block font-semibold">{f.k}</span>
                    <span className="block text-sm text-muted-foreground">{f.v}</span>
                  </span>
                  {i < FLOW.length - 1 && (
                    <ArrowRight aria-hidden="true" className="absolute -bottom-[14px] left-[30px] z-10 h-4 w-4 rotate-90 text-primary-bright" />
                  )}
                </li>
              ))}
            </ol>
            <ul className="mt-6 space-y-2" aria-label="Reasons Saekhi gives, in its own words">
              {WHYS.map((w) => (
                <li key={w} className="rounded-2xl bg-paper px-4 py-3 font-app text-[14px] leading-snug text-ink shadow-card">
                  <span className="mr-2 text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Why</span>
                  {w}
                </li>
              ))}
            </ul>
          </Reveal>
        </div>
      </div>
    </section>
  );
}
