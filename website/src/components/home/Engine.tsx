import { useEffect, useRef, useState, type ReactNode } from "react";
import { AnimatePresence, m } from "framer-motion";
import { Camera, MessageCircle, Mic } from "lucide-react";
import { HorizonDemo } from "@/components/home/CloudPreview";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Hand } from "@/components/site/Notebook";
import { Reveal } from "@/components/site/Reveal";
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

/** What is thinking, and where. */
const STACK: { name: string; what: string; where: ReactNode }[] = [
  { name: "Text recognition", what: "A neural model reads the words in screenshots, photos and scanned pages.", where: "on your phone" },
  { name: "Speech to text", what: "What you say becomes words, on the phone wherever it has an on-device model.", where: "on your phone" },
  { name: "The reader", what: "Finds the dates, times, places, and the things you said you'd do, in ordinary sentences.", where: "Saekhi's engine" },
  { name: "The memory model", what: "FSRS-6: for everything you learn, how firmly you hold it and how hard it is for you, so it comes back just before you'd forget.", where: "Saekhi's engine" },
  { name: "Your calibration", what: "After 200 of your own reviews it learns four numbers: how long you focus, how much new is too much, when a card has stopped paying, how hard a topic starts for you.", where: "Saekhi's engine" },
  { name: "The planner", what: "Orders every road by what stands on what, then fits today's step around your routine, sleep, screen time and steps, each only with your yes.", where: "Saekhi's engine" },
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
      <div role="tablist" aria-label="Pick something to hand Saekhi" className="flex flex-wrap gap-2">
        {(Object.keys(INPUTS) as Kind[]).map((k) => {
          const I = INPUTS[k].icon;
          return (
            <button
              key={k}
              type="button"
              role="tab"
              aria-selected={k === kind}
              aria-controls="engine-run"
              onClick={() => play(k)}
              className={cn(
                "inline-flex items-center gap-2 rounded-md border-2 px-4 py-2 text-sm font-semibold transition-colors",
                k === kind ? "border-foreground bg-foreground text-background" : "border-border text-muted-foreground hover:border-foreground/50 hover:text-foreground",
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
                "relative flex min-h-[15rem] flex-col rounded-lg border p-4 transition-[border-color,background-color] duration-500",
                on ? "border-primary-bright/60 bg-surface" : "border-border bg-surface/40",
              )}
            >
              <p className="flex items-center gap-2 text-sm font-semibold">
                <span className={cn("grid h-6 w-6 place-items-center rounded-full text-xs tabular-nums transition-colors", on ? "bg-primary-bright text-background" : "bg-surface-2 text-muted-foreground")}>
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
                          <p className="mt-2 rounded-md bg-paper px-3 py-2 font-app text-[0.9rem] text-ink">{it.spans.map((s) => s.text).join("")}</p>
                          <p className="mt-2 text-xs text-muted-foreground">{it.read}</p>
                        </>
                      )}
                      {i === 1 && (
                        <>
                          <p className="rounded-md bg-paper px-3 py-2 font-app text-[0.9rem] leading-loose text-ink">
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
                        <ol className="space-y-1.5 rounded-md bg-paper p-2 font-app text-ink">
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
                      {i === 3 && <p className="font-hand text-[1.2rem] leading-snug text-primary-bright">{it.why}</p>}
                    </m.div>
                  )}
                </AnimatePresence>
              </div>
            </div>
          );
        })}
      </div>
      <p className="mt-3 text-sm text-muted-foreground">
        All four steps happen on your phone, offline. Nothing is kept without your tap.
      </p>
    </div>
  );
}

export function Engine() {
  return (
    <section id="ai" className="lazy-section band-ink section overflow-x-clip border-y" aria-labelledby="ai-title">
      <div className="container">
        <Reveal className="max-w-3xl">
          <p className="eyebrow">inside Saekhi</p>
          <h2 id="ai-title" className="h-section mt-3">
            AI where it understands. <span className="accent-word">Maths where it decides.</span>
          </h2>
          <p className="lede mt-5">
            Your phone does the reading and the listening. Saekhi's engine does the planning, and can show its working for
            every step. Hand it something, and watch.
          </p>
        </Reveal>

        <Reveal className="mt-12">
          <Pipeline />
        </Reveal>

        <div className="mt-24 grid items-start gap-14 lg:grid-cols-[minmax(0,1fr)_auto] lg:gap-20">
          <div>
            <Reveal>
              <h3 className="font-display text-3xl font-bold md:text-4xl">What's thinking, and where.</h3>
            </Reveal>
            <Reveal className="mt-8">
              <dl className="divide-y divide-dashed divide-border border-y border-dashed">
                {STACK.map((s) => (
                  <div key={s.name} className="grid gap-1 py-4 sm:grid-cols-[11rem_1fr_auto] sm:gap-6">
                    <dt className="font-semibold">{s.name}</dt>
                    <dd className="leading-relaxed text-muted-foreground">{s.what}</dd>
                    <dd className="flex items-start gap-2 sm:justify-end">
                      <Hand tone="pencil" className="whitespace-nowrap text-base">
                        {s.where}
                      </Hand>
                      <Status />
                    </dd>
                  </div>
                ))}
                <div className="grid gap-1 py-4 sm:grid-cols-[11rem_1fr_auto] sm:gap-6">
                  <dt className="flex items-center gap-2 font-semibold">
                    <HorizonMark className="h-5 w-5 text-coming" /> Saekhi Horizon
                  </dt>
                  <dd className="leading-relaxed text-muted-foreground">
                    A large language model in the cloud, off until you turn it on: it drafts a road from a goal in your own
                    words, reshapes it around your week, and explains a step another way. It gets a short brief, never your
                    notes, and the engine checks every draft before you see it.
                  </dd>
                  <dd className="flex items-start gap-2 sm:justify-end">
                    <Hand tone="pencil" className="whitespace-nowrap text-base">
                      in the cloud
                    </Hand>
                    <Status state="building" />
                  </dd>
                </div>
              </dl>
            </Reveal>
            <Reveal className="mt-8">
              <p className="font-hand text-2xl leading-snug text-primary-bright">
                Every suggestion comes with its reason. Nothing an AI says is kept until you say yes.
              </p>
            </Reveal>
          </div>

          <Reveal delay={120} className="mx-auto">
            <Hand tone="pencil" className="mb-3 block text-center text-lg">
              Horizon, as we're building it
            </Hand>
            <HorizonDemo />
          </Reveal>
        </div>
      </div>
    </section>
  );
}
