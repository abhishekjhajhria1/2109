import { ArrowRight, KeyRound, ShieldCheck, Smartphone, type LucideIcon } from "lucide-react";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Status } from "@/components/ui/badge";
import { CloudPreview } from "@/components/home/CloudPreview";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { cn } from "@/lib/utils";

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
 *   I-33). CloudPreview shows the design, and says it is one.
 * - Your own key, Live (ADR-0070, ADR-0143).
 * And the rule under all three: an AI only proposes; the core decides and can
 * say why, and nothing a model returns is kept without a yes (I-31,
 * dec-core-decides-ai-words).
 */

type Side = { icon: LucideIcon | typeof HorizonMark; name: string; where: string; building?: boolean; items: string[]; foot: string };

const SIDES: Side[] = [
  {
    icon: Smartphone,
    name: "On your phone",
    where: "Always on. Works offline. Never leaves the phone.",
    items: [
      "Reads the words in a screenshot, a photo or a scanned page",
      "Turns what you say into words, on the phone where it can",
      "Finds the dates, times and places in what you keep",
      "Turns “remind me to call Mum at 6” into a task",
      "Plans today around your routine and how you are",
      "Learns how fast you forget, and brings each thing back just in time",
      "Answers questions about what you kept, from your own notes",
    ],
    foot: "Free, with no account.",
  },
  {
    icon: HorizonMark,
    name: "Saekhi Horizon",
    where: "In the cloud. What we're building now: it looks further ahead. Off until you turn it on.",
    building: true,
    items: [
      "Answers your questions in depth: why is this wrong, show me another way",
      "Turns any goal, in your own words, into a road",
      "Reshapes your road around your routine and where you're stuck",
      "Explains a topic at your level, with an example from your life",
    ],
    foot: "It gets a short brief, never your notes.",
  },
  {
    icon: KeyRound,
    name: "Your own AI",
    where: "Bring a key from an AI provider you already use. Off whenever you like.",
    items: ["Explains any topic on your road", "Writes a note on something you saved", "Words an answer from the passages Saekhi found"],
    foot: "The key stays in your phone's keystore.",
  },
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

        <ul className="mt-14 grid gap-4 lg:grid-cols-[1.15fr_1fr_0.85fr]">
          {SIDES.map((s, i) => (
            <Reveal
              as="li"
              key={s.name}
              delay={i * 90}
              className={cn(
                "flex flex-col rounded-3xl border p-6 md:p-8",
                s.building ? "border-coming/40 bg-[linear-gradient(180deg,hsl(var(--coming)/0.08),transparent_60%)]" : "bg-surface/70",
              )}
            >
              <div className="flex items-start justify-between gap-4">
                <span className="grid h-11 w-11 place-items-center rounded-xl bg-primary-bright/15 text-primary-bright">
                  <s.icon className="h-5 w-5" aria-hidden="true" />
                </span>
                <Status state={s.building ? "building" : "live"} />
              </div>
              <h3 className="mt-5 font-display text-2xl font-bold md:text-3xl">{s.name}</h3>
              <p className="mt-1 text-sm text-muted-foreground">{s.where}</p>
              <ul className="mt-6 space-y-3">
                {s.items.map((t) => (
                  <li key={t} className="flex gap-3 text-[15px] leading-snug">
                    <span aria-hidden="true" className={cn("mt-[7px] h-1.5 w-1.5 shrink-0 rounded-full", s.building ? "bg-coming" : "bg-primary-bright")} />
                    {t}
                  </li>
                ))}
              </ul>
              <p className="mt-auto pt-6 text-sm font-semibold text-muted-foreground">{s.foot}</p>
            </Reveal>
          ))}
        </ul>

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
