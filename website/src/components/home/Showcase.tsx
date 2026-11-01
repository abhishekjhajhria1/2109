import { useRef, useState, type KeyboardEvent, type ReactNode } from "react";
import { BellRing, CalendarDays, Check, GraduationCap, Route, Sparkles, type LucideIcon } from "lucide-react";
import { GoalToPlan } from "@/components/site/GoalToPlan";
import { HorizonDemo } from "@/components/home/CloudPreview";
import { Flashcard } from "@/components/home/Flashcard";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Phone, Shot } from "@/components/site/Phone";
import { Tilt } from "@/components/site/Depth";
import { Lens } from "@/components/site/Lens";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { Status, type State } from "@/components/ui/badge";
import { act } from "@/lib/act";
import { cn } from "@/lib/utils";

/*
 * See it work (1 Nov 2026). sarvam.ai shows its products in one big framed
 * panel with a row of tabs over it, each tab a real screen of the product;
 * this is Saekhi's: the road to a goal, the day, learning that stays, and
 * Saekhi Horizon - the first three in the beta today, the fourth being built
 * and said to be. Every panel is in the page's HTML (only hidden), so the
 * page reads whole without scripts, and each demo starts when its tab opens.
 *
 * What it absorbed: "Your day" (Day.tsx, the diary of one day) and "Your
 * road" (Road.tsx, the goals, the Path, the card) from the notebook build,
 * and Horizon's preview from Inside Saekhi.
 */

type Tab = { id: string; icon: LucideIcon | typeof HorizonMark; label: string; state: State };
const TABS: Tab[] = [
  { id: "road", icon: Route, label: "Your road", state: "live" },
  { id: "day", icon: CalendarDays, label: "Your day", state: "live" },
  { id: "learn", icon: GraduationCap, label: "Learn and keep", state: "live" },
  { id: "horizon", icon: HorizonMark, label: "Horizon", state: "building" },
];

const DIARY = [
  { at: "07:30", what: "A short brief: what's due today, and the one thing to do first." },
  { at: "08:40", what: "“CN quiz shifted to 9” lands in the class group. One tap, and it's in today." },
  { at: "11:20", what: "A screenshot of the shortlist. The date and the room are read for you." },
  { at: "18:00", what: "It rings for today's step: twenty minutes of Integers, then six cards." },
  { at: "22:30", what: "A look back. Whatever didn't happen moves to tomorrow, without the guilt." },
];

function Ticks({ items }: { items: string[] }) {
  return (
    <ul className="mt-7 space-y-3">
      {items.map((t) => (
        <li key={t} className="flex gap-3 leading-snug text-foreground/85">
          <span aria-hidden="true" className="mt-0.5 grid h-5 w-5 shrink-0 place-items-center rounded-full bg-primary/10 text-primary">
            <Check className="h-3 w-3" strokeWidth={3} />
          </span>
          {t}
        </li>
      ))}
    </ul>
  );
}

function Copy({ n, title, body, state, children }: { n: string; title: string; body: ReactNode; state: State; children?: ReactNode }) {
  return (
    <div className="flex flex-col">
      <div className="flex items-center gap-3">
        <span className="text-sm tabular-nums text-muted-foreground">{n}</span>
        <Status state={state} />
      </div>
      <h3 className="mt-5 text-[2rem] leading-[1.08] md:text-[2.6rem]">{title}</h3>
      <p className="mt-4 text-[1.05rem] leading-relaxed text-muted-foreground">{body}</p>
      {children}
    </div>
  );
}

/** Where a demo stands: a soft corner of sunrise behind it, as sarvam.ai lights its screens. */
function Stage({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <div
      className={cn(
        "relative flex min-h-[560px] items-center justify-center overflow-hidden rounded-[1.75rem] bg-surface-2/60 px-4 py-10 [perspective:1400px] sm:px-8",
        "bg-[radial-gradient(70%_60%_at_100%_100%,hsl(var(--sun-soft)/0.4),transparent_62%),radial-gradient(70%_60%_at_0%_100%,hsl(var(--dawn)/0.5),transparent_62%)]",
        className,
      )}
    >
      {children}
    </div>
  );
}

function Road() {
  return (
    <>
      <Copy
        n="01"
        state="live"
        title="The whole road, a step a day."
        body="Pick an exam, a job or a skill from 83 roadmaps. Saekhi lays the steps in the order each one builds on the last, and fits today's step into your day."
      >
        <Ticks
          items={[
            "CAT, GMAT and GRE, a data analyst's job, cloud skills, speaking to a room",
            "Every step says what it opens: “Integers next: 41 concepts stand on it.”",
            "Today's step lands beside your classes, at the hour you chose",
          ]}
        />
      </Copy>
      <Stage>
        <Tilt max={5} className="w-full">
          <GoalToPlan />
        </Tilt>
      </Stage>
    </>
  );
}

function Day() {
  return (
    <>
      <Copy
        n="02"
        state="live"
        title="A messy day, sorted."
        body="Messages, screenshots, notices, things you say out loud. Hand Saekhi anything, from any app, and it lands in the right place in your day."
      >
        <ol className="mt-7 divide-y border-y">
          {DIARY.map((d) => (
            <li key={d.at} className="grid grid-cols-[3.5rem_1fr] gap-3 py-3 text-[0.97rem] leading-snug">
              <span className="font-medium tabular-nums text-primary-bright">{d.at}</span>
              <span className="text-foreground/85">{d.what}</span>
            </li>
          ))}
          <li className="grid grid-cols-[3.5rem_1fr] items-center gap-3 py-3 text-[0.97rem] leading-snug text-muted-foreground">
            <Status state="next" className="justify-self-start" />
            <span>When one thing moves, the whole day re-plans itself.</span>
          </li>
        </ol>
      </Copy>
      <Stage>
        <Tilt className="w-[250px] sm:w-[270px]">
          <Phone>
            <Shot
              name="things-to-do"
              alt="Saekhi's Things to do: anything you mean to do, with a date or without; the ones with a date are planned into your day. Hand in the essay, due today at 7 pm; come back to a line from a lecture, planned today at 7:05 pm."
            />
          </Phone>
          <div aria-hidden="true" className="absolute -left-10 top-[16%] w-[220px] sm:-left-28" style={{ transform: "translateZ(70px)" }}>
            <div className="bob liquid rounded-2xl p-3" style={{ ["--t" as string]: "7s" }}>
              <p className="flex items-center gap-1.5 text-[10.5px] font-medium text-muted-foreground">
                <Sparkles className="h-3 w-3 text-primary" /> Found in a message you kept
              </p>
              <p className="mt-1 text-[13px] font-semibold leading-snug">CN quiz · Thursday 9:00 · LT-1</p>
              <p className="mt-2 inline-flex rounded-full bg-primary px-2.5 py-1 text-[11px] font-semibold text-white">Add to Thursday</p>
            </div>
          </div>
          <div aria-hidden="true" className="absolute -right-8 bottom-[18%] w-[220px] sm:-right-24" style={{ transform: "translateZ(50px)" }}>
            <div className="bob liquid rounded-2xl p-3" style={{ ["--t" as string]: "8s", ["--d" as string]: "-3s" }}>
              <p className="flex items-center gap-1.5 text-[10.5px] font-medium text-muted-foreground">
                <BellRing className="h-3 w-3 text-primary" /> Saekhi · 18:00
              </p>
              <p className="mt-1 text-[13px] font-semibold leading-snug">Time for Integers</p>
              <p className="text-[12px] leading-snug text-muted-foreground">About 20 minutes, then six cards.</p>
              <p className="mt-1.5 flex gap-4 text-[11.5px] font-semibold text-primary">
                <span>Done</span>
                <span>Later</span>
              </p>
            </div>
          </div>
        </Tilt>
      </Stage>
    </>
  );
}

function Learn() {
  return (
    <>
      <Copy
        n="03"
        state="live"
        title="Every step taught. Then kept."
        body="Over 1,900 steps come with a lesson in plain words, an everyday example and one line to remember. Then Saekhi tests you, and brings each one back just before you'd forget it."
      >
        <Ticks
          items={[
            "A memory model (FSRS-6) for every card you learn",
            "After 200 of your reviews, it tunes four numbers to you",
            "Try the card: it's CAT Quant's real one, word for word",
          ]}
        />
      </Copy>
      <Stage>
        <Tilt max={6} className="flex w-full items-center justify-center gap-6 max-md:flex-col">
          <div className="w-full max-w-[330px]" style={{ transform: "translateZ(50px)" }}>
            <Flashcard />
          </div>
          <div className="w-[200px] shrink-0 max-md:hidden">
            <Phone>
              <Shot name="today" alt="Saekhi's Today: You keep missing Factors and multiples; if you stopped today, 12 of the 26 things you know will have faded by the exam; Begin review, 10 cards, 5 minutes." />
            </Phone>
          </div>
        </Tilt>
      </Stage>
    </>
  );
}

function Horizon() {
  return (
    <>
      <Copy
        n="04"
        state="building"
        title="Horizon: say the goal in your own words."
        body={
          <>
            The part we're building now. A large language model in the cloud, off until you turn it on: it drafts a road from a
            goal in your own words, reshapes it around your week, and explains a step another way. It gets a short brief, never
            your notes, and Saekhi's engine checks every draft before you see it.
          </>
        }
      >
        <p className="mt-7 rounded-2xl border border-coming/25 bg-coming/[0.06] px-4 py-3 text-sm leading-relaxed text-foreground/80">
          A preview of the design, playing on the right. It is not in the app yet.
        </p>
      </Copy>
      <Stage>
        <Tilt max={6}>
          <HorizonDemo />
        </Tilt>
      </Stage>
    </>
  );
}

const PANELS: Record<string, () => ReactNode> = { road: Road, day: Day, learn: Learn, horizon: Horizon };

export function Showcase() {
  const [on, setOn_] = useState(TABS[0].id);
  // The student on the page acts out the tab that is open (Student.tsx).
  const setOn = (id: string) => {
    setOn_(id);
    act({ kind: "tab", id });
  };
  const tabs = useRef<(HTMLButtonElement | null)[]>([]);
  const key = (e: KeyboardEvent, i: number) => {
    const d = e.key === "ArrowRight" ? 1 : e.key === "ArrowLeft" ? -1 : 0;
    if (!d) return;
    e.preventDefault();
    const next = (i + d + TABS.length) % TABS.length;
    setOn(TABS[next].id);
    tabs.current[next]?.focus();
  };
  return (
    <section id="see" className="lazy-section section overflow-x-clip pt-16 md:pt-24" aria-labelledby="see-title">
      <div className="container">
        <SectionHead center eyebrow="See it work" title={<span id="see-title">One assistant for the goal and the day.</span>} />

        <Reveal className="relative mt-14">
          <div
            aria-hidden="true"
            className="absolute -inset-x-[12%] bottom-[6%] top-[14%] -z-10 bg-[radial-gradient(38%_55%_at_0%_50%,hsl(var(--dawn)),transparent_72%),radial-gradient(38%_55%_at_100%_50%,hsl(var(--dawn)),transparent_72%)] opacity-80"
          />
          <div className="glass rounded-[2rem] p-1.5 sm:p-2">
            <div role="tablist" aria-label="What Saekhi does" className="relative grid grid-cols-2 gap-1 rounded-[1.6rem] bg-white/40 p-1 sm:flex">
              <Lens index={TABS.findIndex((t) => t.id === on)} className="!rounded-[1.25rem]" />
              {TABS.map((t, i) => {
                const I = t.icon;
                const sel = t.id === on;
                return (
                  <button
                    key={t.id}
                    ref={(el) => {
                      tabs.current[i] = el;
                    }}
                    type="button"
                    role="tab"
                    id={`tab-${t.id}`}
                    aria-selected={sel}
                    aria-controls={`panel-${t.id}`}
                    tabIndex={sel ? 0 : -1}
                    data-lens-item=""
                    onClick={() => setOn(t.id)}
                    onKeyDown={(e) => key(e, i)}
                    className={cn(
                      "relative z-10 flex min-h-11 flex-1 items-center justify-center gap-2 whitespace-nowrap rounded-[1.25rem] px-3 py-2.5 text-[0.9rem] transition-colors duration-300 sm:px-4 sm:text-[0.95rem]",
                      sel ? "text-indigo" : "text-muted-foreground hover:text-foreground",
                    )}
                  >
                    <I className="h-4 w-4" aria-hidden="true" />
                    {t.label}
                    {t.state === "building" && <span aria-hidden="true" className="h-1.5 w-1.5 rounded-full bg-coming" />}
                  </button>
                );
              })}
            </div>
            {TABS.map((t) => {
              const P = PANELS[t.id];
              return (
                <div
                  key={t.id}
                  id={`panel-${t.id}`}
                  role="tabpanel"
                  aria-labelledby={`tab-${t.id}`}
                  hidden={t.id !== on}
                  // The class decides, not only the attribute: a display utility outranks [hidden].
                  className={cn(t.id === on ? "grid" : "hidden", "mt-1.5 items-center gap-10 rounded-[1.6rem] bg-surface p-6 sm:mt-2 sm:p-8 lg:grid-cols-[minmax(0,0.8fr)_minmax(0,1.2fr)] lg:gap-14 lg:p-12")}
                >
                  <P />
                </div>
              );
            })}
          </div>
        </Reveal>
      </div>
    </section>
  );
}
