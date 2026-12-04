import { useMemo, useState } from "react";
import { AnimatePresence, m } from "framer-motion";
import { BookOpen, Clock, Coffee, Footprints, GraduationCap, Moon, Pause, Smartphone, Smile, type LucideIcon } from "lucide-react";
import { AppNav, Phone, StatusBar } from "@/components/site/Phone";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { planDay, type Block, type DayInputs } from "@/lib/plan";
import { cn } from "@/lib/utils";

type Choice<K extends keyof DayInputs> = { key: K; icon: LucideIcon; label: string; options: [DayInputs[K], string][] };

const CHOICES = [
  { key: "routine", icon: Clock, label: "You study", options: [[30, "30 min"], [60, "1 hour"], [90, "1½ hours"]] },
  { key: "sleep", icon: Moon, label: "Last night", options: [["full", "8 hours"], ["short", "5 hours"]] },
  { key: "screens", icon: Smartphone, label: "Screens today", options: [["light", "2 hours"], ["heavy", "5 hours"]] },
  { key: "steps", icon: Footprints, label: "Steps by 3 pm", options: [["moving", "6,000"], ["still", "1,200"]] },
  { key: "evening", icon: Smile, label: "Yesterday felt", options: [["good", "Good"], ["low", "Low"]] },
  { key: "exam", icon: GraduationCap, label: "Your exam", options: [["far", "In 2 months"], ["near", "In 10 days"]] },
] as Choice<keyof DayInputs>[];

/** How Saekhi is careful, each a rule in the code (ADR-0103, 0138, 0141, 0073). */
const CAREFUL = [
  { title: "Quiet at night", body: "Nothing is planned or rung between 11 pm and 7 am, or after 10:30 following a short night." },
  { title: "No nudge you didn't ask for", body: "If you never said when you study, Saekhi never nudges you to." },
  { title: "Nudges that listen", body: "They start rare, grow only when you act on them, and a kind you keep ignoring stops." },
  { title: "Every signal starts off", body: "Sleep, steps, screen time, which apps: each only after your yes, and each can be turned off." },
  { title: "Read, used, never kept", body: "Sleep, steps and apps are read on your phone to plan the day, and never written down." },
  { title: "It checks itself", body: "From your own reviews it finds out whether short nights cost your recall, and says so only with enough evidence." },
];

/** A smaller headline, as the home page's promises set theirs (film.css .promises b): Newsreader 400 at its text size. */
const HEAD = "font-display font-normal tracking-normal [font-variation-settings:'opsz'_24]";
/** A label inside a section: the film's small capitals, in ivory - the section's own label is the one in gold. */
const SUB_KICK = "text-[11.5px] font-medium uppercase leading-[1.2] tracking-[0.24em] text-muted-foreground";

const KIND: Record<Block["kind"], LucideIcon> = { rest: Coffee, walk: Footprints, break: Pause, work: BookOpen };

function Segmented<K extends keyof DayInputs>({ c, value, set }: { c: Choice<K>; value: DayInputs[K]; set: (v: DayInputs[K]) => void }) {
  return (
    <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-2 py-3.5">
      <span className="flex items-center gap-3 text-[15px]">
        <c.icon className="h-4 w-4 text-faint" aria-hidden="true" />
        {c.label}
      </span>
      <div role="radiogroup" aria-label={c.label} className="flex rounded-[2px] p-[3px] shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.13)]">
        {c.options.map(([v, label]) => (
          <button
            key={String(v)}
            type="button"
            role="radio"
            aria-checked={value === v}
            onClick={() => set(v)}
            className={cn(
              "min-h-[36px] rounded-[1px] px-3 text-[13px] font-medium transition-colors duration-200",
              value === v ? "bg-foreground text-background" : "text-muted-foreground hover:text-foreground",
            )}
          >
            {label}
          </button>
        ))}
      </div>
    </div>
  );
}

/**
 * "It plans around your life" (the owner, 30 Oct 2026: show how Saekhi plans
 * the day by the reader's routine and how mindful it is). Set the evening's
 * facts and the phone re-plans it by the engine's own rules (lib/plan.ts);
 * then the rules that keep it careful. Since 4 Dec 2026 in the film's page:
 * the choices between hairlines, each a 2px frame with the chosen one in
 * ivory, and the rules set as the home page's promises (film.css). The phone
 * keeps the app's own light theme.
 */
export function Rhythm() {
  const [d, setD] = useState<DayInputs>({ routine: 60, sleep: "full", screens: "light", steps: "moving", evening: "good", exam: "far" });
  const plan = useMemo(() => planDay(d), [d]);
  const head = plan.reasons.length ? plan.reasons : [`A full evening: about ${plan.minutes} minutes.`];

  return (
    <section id="rhythm" className="lazy-section relative border-t py-[clamp(84px,14vh,160px)]" aria-labelledby="rhythm-title">
      <div className="container">
        <SectionHead
          eyebrow="It plans around your life"
          title={
            <span id="rhythm-title">
              Your day, planned around <em className="text-gold-hot">how you are.</em>
            </span>
          }
          lede="If you let it, Saekhi notices how you slept, how long you've been on screens, how much you've moved and how yesterday felt, and plans your evening around it. Try it."
        />

        <div className="mt-[clamp(48px,7vw,88px)] grid items-start gap-14 lg:grid-cols-[minmax(0,1fr)_auto] lg:gap-24">
          <Reveal>
            <div className="divide-y border-y">
              {CHOICES.map((c) => (
                <Segmented key={c.key} c={c} value={d[c.key]} set={(v) => setD((x) => ({ ...x, [c.key]: v }))} />
              ))}
            </div>
            <p className="mt-5 max-w-[34rem] text-sm leading-relaxed text-muted-foreground">
              Sleep, screens, steps and how the day felt are each off until you turn them on, and none of it leaves your phone.
            </p>
          </Reveal>

          <Reveal delay={120} className="mx-auto w-[290px] sm:w-[310px]">
            <Phone>
              <StatusBar />
              <div className="px-5 pt-6">
                <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Thursday</p>
                <p className="mt-1 font-serif text-[26px] leading-none tracking-tight">Tonight</p>
              </div>
              <div className="mx-4 mt-4 space-y-1 rounded-xl bg-ink px-3 py-2.5 text-[12px] leading-snug text-white" aria-live="polite">
                {head.map((r) => (
                  <p key={r}>{r}</p>
                ))}
              </div>
              <ol className="mt-3 space-y-1.5 px-4">
                <AnimatePresence initial={false} mode="popLayout">
                  {plan.blocks.map((b) => {
                    const Icon = KIND[b.kind];
                    return (
                      <m.li
                        key={b.title}
                        layout
                        initial={{ opacity: 0, x: 16 }}
                        animate={{ opacity: 1, x: 0 }}
                        exit={{ opacity: 0, x: -16, transition: { duration: 0.18 } }}
                        transition={{ type: "spring", stiffness: 420, damping: 34 }}
                        className={cn("flex items-center gap-3 rounded-xl px-3 py-2", b.kind === "work" ? "bg-white" : "bg-primary/10")}
                      >
                        <span className="w-10 shrink-0 text-[12px] font-semibold tabular-nums text-primary">{b.at}</span>
                        <span className="min-w-0 flex-1">
                          <span className="block text-[13px] font-semibold leading-snug">{b.title}</span>
                          <span className="block truncate text-[11px] leading-snug text-ink-soft">{b.sub}</span>
                        </span>
                        <span className="flex shrink-0 items-center gap-1 text-[11px] tabular-nums text-ink-soft">
                          <Icon className="h-3 w-3" aria-hidden="true" />
                          {b.minutes}m
                        </span>
                      </m.li>
                    );
                  })}
                </AnimatePresence>
              </ol>
              <div className="absolute inset-x-4 bottom-[70px] space-y-1 rounded-xl border border-ink/10 bg-white/90 px-3 py-2 text-[11px] leading-snug text-ink-soft">
                <p>{plan.nudge}</p>
                <p>{plan.quiet}</p>
              </div>
              <AppNav active="today" />
            </Phone>
            <p className="mt-5 text-center text-xs leading-relaxed text-faint">
              An illustration, by the rules Saekhi's engine follows. Your own plan is worked out on your phone, from your own day.
            </p>
          </Reveal>
        </div>

        <Reveal className="mt-[clamp(72px,10vw,128px)]">
          <p className={SUB_KICK}>Careful, by design</p>
        </Reveal>
        <ul className="mt-7 grid gap-x-[clamp(28px,4vw,64px)] sm:grid-cols-2 lg:grid-cols-3">
          {CAREFUL.map((c, i) => (
            <Reveal as="li" key={c.title} delay={(i % 3) * 70} className="border-t pb-7 pt-[22px]">
              <span className={`${HEAD} block text-[22px] leading-[1.18]`}>{c.title}</span>
              <span className="mt-2 block text-[15.5px] text-muted-foreground">{c.body}</span>
            </Reveal>
          ))}
        </ul>
      </div>
    </section>
  );
}
