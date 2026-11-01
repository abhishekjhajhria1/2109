import { useEffect, useRef, useState } from "react";
import { AnimatePresence, m } from "framer-motion";
import { AudioLines, Brain, Calculator, Camera, CalendarClock, MessageCircle, Mic, ScanText, SlidersHorizontal } from "lucide-react";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Reveal } from "@/components/site/Reveal";
import { Lens } from "@/components/site/Lens";
import { Status } from "@/components/ui/badge";
import { cn } from "@/lib/utils";

/*
 * Inside Saekhi (the owner, 1 Nov 2026: "Adding more in depth application or
 * use of ai"). One thing, followed through the real pipeline: read (ML Kit
 * text recognition, or on-device speech where the phone has it), understand
 * (the core's reader: dates, times, places, and what you said you'd do -
 * ADR-0111, ADR-0116), plan (it lands in the day), explain (the reason, said).
 * Then what is thinking, and where: the neural models that read and listen on
 * the phone; the core's memory model (FSRS-6, ADR-0008), the four numbers it
 * learns from the reader's own reviews after 200 of them (ADR-0029), and the
 * planner; and Saekhi Horizon, the cloud model being built, whose every draft
 * the engine checks (dec-core-decides-ai-words). Nothing here is claimed past
 * what the code does.
 */

type Kind = "chat" | "notice" | "voice";
type Span = { text: string; tag?: string };

const INPUTS: Record<
  Kind,
  {
    tab: string;
    icon: typeof Mic;
    from: string;
    read: string;
    spans: Span[];
    row: { at: string; title: string; sub: string };
    why: string;
  }
> = {
  chat: {
    tab: "A message",
    icon: MessageCircle,
    from: "Shared from WhatsApp · CSE ’27",
    read: "Shared as text, so there's nothing to read off an image.",
    spans: [{ text: "CN quiz", tag: "what" }, { text: " shifted to " }, { text: "Thursday", tag: "day" }, { text: " " }, { text: "9 am", tag: "time" }, { text: ", " }, { text: "LT-1", tag: "place" }, { text: ". Bring calculators." }],
    row: { at: "09:00", title: "CN quiz", sub: "Thursday · LT-1" },
    why: "Found in a message you kept: a day, a time and a room. One tap puts it on Thursday at 9, with a reminder you answer Done or Later.",
  },
  notice: {
    tab: "A photo of a notice",
    icon: Camera,
    from: "Photo of the department notice board",
    read: "A neural model reads the words off the photo, on your phone.",
    spans: [{ text: "Guest lecture", tag: "what" }, { text: " · Prof. R. Menon · " }, { text: "Today", tag: "day" }, { text: " " }, { text: "4:00 PM", tag: "time" }, { text: " · " }, { text: "LT-2", tag: "place" }],
    row: { at: "16:00", title: "Guest lecture", sub: "Today · LT-2" },
    why: "Read off a photo of a notice board, without the picture leaving your phone. One tap, and the lecture is in today's plan.",
  },
  voice: {
    tab: "Something you say",
    icon: Mic,
    from: "Said aloud, three seconds",
    read: "Speech becomes words, on the phone where it can.",
    spans: [{ text: "Remind me to " }, { text: "call Mum", tag: "what" }, { text: " at " }, { text: "6", tag: "time" }],
    row: { at: "18:00", title: "Call Mum", sub: "Said aloud" },
    why: "“Remind me to…” is something you said you'd do, so it becomes a task with a time. It rings at 6.",
  },
};

const TAG_TONE: Record<string, string> = {
  what: "bg-[hsl(52_100%_62%/0.85)] text-ink",
  day: "bg-[hsl(205_80%_80%)] text-ink",
  time: "bg-[hsl(228_90%_84%)] text-ink",
  place: "bg-[hsl(141_55%_78%)] text-ink",
};

const STEPS = ["Read", "Understand", "Plan", "Explain"];

const TODAY = [
  { at: "09:00", title: "Lab", sub: "Physics lab, B-block" },
  { at: "18:00", title: "Integers", sub: "20 minutes · your road" },
];

/** What is thinking, and where (since 1 Nov 2026 in sarvam.ai's three columns). */
const PHONE = [
  { icon: ScanText, name: "Text recognition", what: "A neural model reads the words in screenshots, photos and scanned pages." },
  { icon: AudioLines, name: "Speech to text", what: "What you say becomes words, on the phone wherever it has an on-device model." },
];
const ENGINE = [
  { icon: CalendarClock, name: "The reader", what: "Finds the dates, times, places, and the things you said you'd do, in ordinary sentences." },
  { icon: Brain, name: "The memory model", what: "FSRS-6: how firmly you hold each thing you learn, so it comes back just before you'd forget." },
  { icon: SlidersHorizontal, name: "Your calibration", what: "After 200 of your reviews it learns four numbers: how long you focus, how much new is too much, when a card has stopped paying, how hard a topic starts for you." },
  { icon: Calculator, name: "The planner", what: "Orders every road by what stands on what, then fits today's step around your routine, sleep, screen time and steps, each only with your yes." },
];
const NUMBERS: [string, string][] = [
  ["roadmaps for exams, jobs and skills", "83"],
  ["steps with a full lesson", "1,906"],
  ["of your reviews before it tunes itself to you", "200"],
  ["ads, trackers or analytics", "0"],
];

function Pipeline() {
  const [kind, setKind] = useState<Kind>("chat");
  const [step, setStep] = useState(0);
  const box = useRef<HTMLDivElement>(null);
  const started = useRef(false);
  const timers = useRef<number[]>([]);

  const play = (k: Kind) => {
    timers.current.forEach(clearTimeout);
    timers.current = [];
    setKind(k);
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) return setStep(4);
    setStep(0);
    [1, 2, 3, 4].forEach((n) => timers.current.push(window.setTimeout(() => setStep(n), 350 + n * 900)));
  };

  useEffect(() => {
    const el = box.current;
    if (!el) return;
    const io = new IntersectionObserver(
      ([e]) => {
        if (!e.isIntersecting || started.current) return;
        started.current = true;
        play("chat");
      },
      { threshold: 0.35 },
    );
    io.observe(el);
    return () => {
      io.disconnect();
      timers.current.forEach(clearTimeout);
    };
  }, []);

  const it = INPUTS[kind];
  const rows = [...TODAY, { ...it.row, fresh: true }].sort((a, b) => a.at.localeCompare(b.at));

  return (
    <div ref={box}>
      <div role="tablist" aria-label="Pick something to hand Saekhi" className="liquid glint relative mx-auto flex w-fit max-w-full flex-wrap justify-center gap-1 rounded-full p-1">
        <Lens index={(Object.keys(INPUTS) as Kind[]).indexOf(kind)} />
        {(Object.keys(INPUTS) as Kind[]).map((k) => {
          const I = INPUTS[k].icon;
          return (
            <button
              key={k}
              type="button"
              role="tab"
              aria-selected={k === kind}
              aria-controls="engine-run"
              data-lens-item=""
              onClick={() => play(k)}
              className={cn(
                "relative z-10 inline-flex min-h-11 items-center gap-2 rounded-full px-4 py-2 text-sm font-medium transition-colors duration-300",
                k === kind ? "text-navy" : "text-muted-foreground hover:text-foreground",
              )}
            >
              <I className="h-4 w-4" aria-hidden="true" />
              {INPUTS[k].tab}
            </button>
          );
        })}
      </div>

      <div id="engine-run" role="tabpanel" aria-label={it.tab} className="mt-6 grid gap-3 lg:grid-cols-4">
        {STEPS.map((name, i) => {
          const on = step > i;
          return (
            <div
              key={name}
              className={cn(
                "liquid relative flex min-h-[15rem] flex-col rounded-[1.4rem] p-4 transition-opacity duration-500",
                on ? "opacity-100" : "opacity-60",
              )}
            >
              <p className="flex items-center gap-2 text-sm font-semibold">
                <span className={cn("grid h-6 w-6 place-items-center rounded-full text-xs tabular-nums transition-colors", on ? "bg-primary-bright text-navy" : "bg-white/10 text-muted-foreground")}>
                  {i + 1}
                </span>
                {name}
              </p>
              <div className="mt-3 flex-1 text-[0.95rem] leading-relaxed">
                <AnimatePresence mode="wait">
                  {on && (
                    <m.div key={kind + i} initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0 }} transition={{ duration: 0.35 }}>
                      {i === 0 && (
                        <>
                          <p className="text-xs text-muted-foreground">{it.from}</p>
                          <p className="mt-2 rounded-xl bg-paper px-3 py-2 font-app text-[0.9rem] text-ink">{it.spans.map((s) => s.text).join("")}</p>
                          <p className="mt-2 text-xs text-muted-foreground">{it.read}</p>
                        </>
                      )}
                      {i === 1 && (
                        <>
                          <p className="rounded-xl bg-paper px-3 py-2 font-app text-[0.9rem] leading-loose text-ink">
                            {it.spans.map((s, k) =>
                              s.tag ? (
                                <mark key={k} className={cn("rounded px-1 py-0.5", TAG_TONE[s.tag])}>
                                  {s.text}
                                  <sub className="ml-1 text-[0.6rem] font-semibold uppercase tracking-wider opacity-70">{s.tag}</sub>
                                </mark>
                              ) : (
                                <span key={k}>{s.text}</span>
                              ),
                            )}
                          </p>
                          <p className="mt-2 text-xs text-muted-foreground">What it is, when, and where, found in the sentence.</p>
                        </>
                      )}
                      {i === 2 && (
                        <ol className="space-y-1.5 rounded-xl bg-paper p-2 font-app text-ink">
                          {rows.map((r) => (
                            <m.li
                              key={r.title}
                              layout="position"
                              initial={"fresh" in r ? { opacity: 0, x: 12 } : false}
                              animate={{ opacity: 1, x: 0 }}
                              className={cn("flex gap-2.5 rounded px-2 py-1.5", "fresh" in r && "bg-white shadow-[0_6px_14px_-10px_rgb(0_0_0/0.5)]")}
                            >
                              <span className={cn("w-10 shrink-0 text-xs font-semibold tabular-nums", "fresh" in r ? "text-primary" : "text-ink-soft")}>{r.at}</span>
                              <span className="min-w-0">
                                <span className="block truncate text-[0.85rem] font-semibold leading-tight">{r.title}</span>
                                <span className="block truncate text-[0.72rem] text-ink-soft">{r.sub}</span>
                              </span>
                            </m.li>
                          ))}
                        </ol>
                      )}
                      {i === 3 && <p className="text-[1.02rem] leading-snug text-foreground">{it.why}</p>}
                    </m.div>
                  )}
                </AnimatePresence>
              </div>
            </div>
          );
        })}
      </div>
      <p className="mt-4 text-center text-sm text-muted-foreground">
        All four steps happen on your phone, offline. Nothing is kept without your tap.
      </p>
    </div>
  );
}

export function Engine() {
  return (
    <section id="ai" className="lazy-section section" aria-labelledby="ai-title">
      <div className="container">
        <div className="band-ink relative isolate overflow-hidden rounded-[2rem] px-5 py-16 sm:px-10 md:rounded-[2.5rem] md:px-14 md:py-24">
          {/* The night before the sunrise: deep blue, a first light low on the horizon. */}
          <div
            aria-hidden="true"
            className="absolute inset-0 -z-10 bg-[radial-gradient(60%_40%_at_50%_0%,hsl(232_70%_30%/0.7),transparent_70%),radial-gradient(50%_35%_at_50%_100%,hsl(256_70%_60%/0.3),transparent_70%),radial-gradient(40%_50%_at_0%_60%,hsl(250_70%_35%/0.45),transparent_70%),radial-gradient(40%_50%_at_100%_60%,hsl(228_80%_40%/0.4),transparent_70%)]"
          />
          <Reveal className="mx-auto max-w-3xl text-center">
            <p className="eyebrow">Inside Saekhi</p>
            <h2 id="ai-title" className="h-section mt-4">
              AI where it understands. <span className="text-gradient">Maths where it decides.</span>
            </h2>
            <p className="lede mt-5">
              Your phone does the reading and the listening. Saekhi's engine does the planning, and can show its working for
              every step. Hand it something, and watch.
            </p>
          </Reveal>

          <Reveal className="mt-12">
            <Pipeline />
          </Reveal>

          <div className="mt-24 grid gap-5 lg:grid-cols-3">
            <Reveal className="frost rounded-[1.6rem] p-6 md:p-7">
              <h3 className="text-[1.75rem] leading-tight">On your phone</h3>
              <p className="mt-2 text-muted-foreground">Neural models that read and listen, without your words leaving the phone.</p>
              <List items={PHONE} />
            </Reveal>
            <Reveal className="frost rounded-[1.6rem] p-6 md:p-7" delay={100}>
              <h3 className="text-[1.75rem] leading-tight">Saekhi's engine</h3>
              <p className="mt-2 text-muted-foreground">Rules and maths that decide, the same way every time, and say why.</p>
              <List items={ENGINE} />
            </Reveal>
            <Reveal className="frost rounded-[1.6rem] p-6 md:p-7" delay={200}>
              <h3 className="text-[1.75rem] leading-tight">By the numbers</h3>
              <p className="mt-2 text-muted-foreground">Counted in the beta, not promised.</p>
              <dl className="mt-6 border-t border-white/10">
                {NUMBERS.map(([label, n]) => (
                  <div key={label} className="flex items-baseline justify-between gap-6 border-b border-white/10 py-4">
                    <dt className="text-[0.95rem] text-muted-foreground">{label}</dt>
                    <dd className="font-display text-[1.9rem] leading-none tabular-nums">{n}</dd>
                  </div>
                ))}
              </dl>
            </Reveal>
          </div>

          <Reveal className="liquid mt-14 grid gap-5 rounded-[1.75rem] p-6 md:grid-cols-[auto_1fr_auto] md:items-center md:gap-8 md:p-8">
            <span className="grid h-14 w-14 place-items-center rounded-2xl bg-[linear-gradient(160deg,hsl(224_90%_72%),hsl(256_62%_60%))] text-white shadow-[0_10px_30px_-10px_hsl(256_62%_60%)]">
              <HorizonMark className="h-7 w-7" />
            </span>
            <div>
              <h3 className="text-[1.6rem] leading-tight">Saekhi Horizon, in the cloud</h3>
              <p className="mt-2 max-w-2xl leading-relaxed text-muted-foreground">
                A large language model, off until you turn it on: it drafts a road from a goal in your own words, reshapes it
                around your week, and explains a step another way. It gets a short brief, never your notes, and the engine checks
                every draft before you see it.
              </p>
            </div>
            <Status state="building" className="justify-self-start md:justify-self-end" />
          </Reveal>
          <p className="mt-8 text-center text-[1.05rem] text-foreground/90">
            Every suggestion comes with its reason. Nothing an AI says is kept until you say yes.
          </p>
        </div>
      </div>
    </section>
  );
}

function List({ items }: { items: { icon: typeof Brain; name: string; what: string }[] }) {
  return (
    <ul className="mt-6 border-t border-white/10">
      {items.map(({ icon: I, name, what }) => (
        <li key={name} className="flex gap-3.5 border-b border-white/10 py-4">
          <I className="mt-0.5 h-[18px] w-[18px] shrink-0 text-primary-bright" aria-hidden="true" />
          <div>
            <p className="font-medium">{name}</p>
            <p className="mt-1 text-[0.93rem] leading-relaxed text-muted-foreground">{what}</p>
          </div>
        </li>
      ))}
    </ul>
  );
}
