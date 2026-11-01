import { useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import { AnimatePresence, m as motion, useReducedMotion } from "framer-motion";
import { Camera, Check, Globe, Image, Mail, MessageCircle, Mic, RotateCcw, type LucideIcon } from "lucide-react";
import { Phone, StatusBar } from "./Phone";
import { Notice } from "./Screens";
import { Doodle } from "./Doodle";
import { cn } from "@/lib/utils";

/**
 * The headline, acted out. A student sits at a desk with six scraps of paper
 * whirling round their head - a WhatsApp message, an email, a screenshot, a
 * notice, something they said, the portal - eyes darting from one to the next.
 * Each scrap is kept with one tap and lands in today's plan at its own time;
 * when the last one lands, the student leans back, calm. Every step is Live in
 * the beta: share, screenshot, photo and voice; dates and places found in what
 * is kept (ADR-0111); a plan for today.
 */
type Kind = "voice" | "chat" | "shot" | "notice" | "mail" | "web";

type Catch = {
  id: string;
  kind: Kind;
  from: string;
  icon: LucideIcon;
  text: string;
  /** Where the scrap floats, round the student's head: phone, then wide screens. */
  place: string;
  tilt: number;
  row: { when: string; title: string; sub: string; at: number; later?: boolean };
};

const CATCHES: Catch[] = [
  {
    id: "mum",
    kind: "voice",
    from: "Said aloud",
    icon: Mic,
    text: "“Remind me to call Mum at 6”",
    place: "left-0 top-0 lg:-left-[8%] lg:top-0",
    tilt: -4,
    row: { when: "18:00", title: "Call Mum", sub: "Said aloud", at: 1800 },
  },
  {
    id: "quiz",
    kind: "chat",
    from: "WhatsApp · CSE ’27",
    icon: MessageCircle,
    text: "CN quiz shifted to Thursday 9 am, LT-1",
    place: "left-[38%] top-[3%] lg:left-[29%] lg:top-[4%]",
    tilt: 3,
    row: { when: "09:00", title: "CN quiz", sub: "LT-1 · WhatsApp", at: 900 },
  },
  {
    id: "lab",
    kind: "shot",
    from: "Screenshot",
    icon: Image,
    text: "Lab record submission: Friday, 5 pm",
    place: "left-0 top-[17%] lg:-left-[2%] lg:top-[19%]",
    tilt: 2,
    row: { when: "Fri", title: "Lab record", sub: "5 pm · screenshot", at: 10_000, later: true },
  },
  {
    id: "talk",
    kind: "notice",
    from: "Photo of a notice",
    icon: Camera,
    text: "Guest lecture today, 4 pm, LT-2",
    place: "left-[40%] top-[20%] lg:left-[27%] lg:top-[23%]",
    tilt: -3,
    row: { when: "16:00", title: "Guest lecture", sub: "LT-2 · notice photo", at: 1600 },
  },
  {
    id: "sac",
    kind: "mail",
    from: "Gmail · Placement cell",
    icon: Mail,
    text: "Day 1 shortlist: report to SAC by 11 am",
    place: "left-0 top-[33%] lg:-left-[10%] lg:top-[37%]",
    tilt: -2,
    row: { when: "11:00", title: "Report to SAC", sub: "Shortlist · Gmail", at: 1100 },
  },
  {
    id: "fee",
    kind: "web",
    from: "College portal",
    icon: Globe,
    text: "Semester fee due 31 October",
    place: "left-[36%] top-[37%] lg:left-[31%] lg:top-[41%]",
    tilt: 4,
    row: { when: "Sat", title: "Semester fee", sub: "Due 31 Oct · portal", at: 20_000, later: true },
  },
];

const GLANCES: (-1 | 0 | 1)[] = [-1, 1, -1, 0, 1, -1, 1, 0];

type Flight = { x: number; y: number };

export function ChaosToPlan({ onDone }: { onDone?: (done: boolean) => void }) {
  const reduce = useReducedMotion();
  const [caught, setCaught] = useState(0);
  const [kept, setKept] = useState(-1);
  const [running, setRunning] = useState(false);
  const [look, setLook] = useState<-1 | 0 | 1>(0);
  const [flights, setFlights] = useState<Record<string, Flight>>({});
  // Once the plan is made, the first thing in it rings: it speaks up, too.
  const [ring, setRing] = useState(false);
  const screen = useRef<HTMLDivElement>(null);
  const cards = useRef<Record<string, HTMLDivElement | null>>({});
  const timers = useRef<number[]>([]);

  const clear = () => {
    timers.current.forEach((t) => window.clearTimeout(t));
    timers.current = [];
  };

  const run = useCallback(() => {
    clear();
    setCaught(0);
    setKept(-1);
    setFlights({});
    setRing(false);
    if (reduce) {
      setCaught(CATCHES.length);
      return;
    }
    setRunning(true);
    const at = (ms: number, f: () => void) => timers.current.push(window.setTimeout(f, ms));
    CATCHES.forEach((c, i) => {
      const start = 1500 + i * 900;
      at(start, () => setKept(i));
      at(start + 380, () => {
        const card = cards.current[c.id]?.getBoundingClientRect();
        const target = screen.current?.getBoundingClientRect();
        if (!card || !target) return;
        setFlights((f) => ({
          ...f,
          [c.id]: {
            x: target.left + target.width / 2 - (card.left + card.width / 2),
            y: target.top + target.height * 0.42 - (card.top + card.height / 2),
          },
        }));
      });
      at(start + 760, () => setCaught(i + 1));
    });
  }, [reduce]);

  // Start the first time it is properly in view - on a phone the hero's
  // words come first, and a show that played off-screen is a show missed.
  const stage = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = stage.current;
    if (!el) return;
    const io = new IntersectionObserver(
      ([e]) => {
        if (!e.isIntersecting) return;
        io.disconnect();
        run();
      },
      { threshold: 0.4 },
    );
    io.observe(el);
    return () => {
      io.disconnect();
      clear();
    };
  }, [run]);

  const done = caught === CATCHES.length;

  // Eyes darting from one scrap to the next, until the plan is made.
  useEffect(() => {
    if (!running || done) {
      setLook(0);
      return;
    }
    let i = 0;
    const t = window.setInterval(() => setLook(GLANCES[i++ % GLANCES.length]), 620);
    return () => window.clearInterval(t);
  }, [running, done]);

  useEffect(() => {
    if (done) setRunning(false);
    onDone?.(done);
    if (!done) return;
    const t = window.setTimeout(() => setRing(true), reduce ? 0 : 1400);
    return () => window.clearTimeout(t);
  }, [done, onDone, reduce]);

  const landed = CATCHES.slice(0, caught).map((c) => c.row);
  const today = landed.filter((r) => !r.later).sort((a, b) => a.at - b.at);
  const later = landed.filter((r) => r.later).sort((a, b) => a.at - b.at);
  const next = today[0];

  return (
    <div ref={stage} className="relative mx-auto h-[620px] w-full max-w-[400px] sm:max-w-[520px] lg:h-[640px] lg:max-w-[560px]">
      <div aria-hidden="true" className="absolute inset-0 -z-10 bg-aurora" />

      <Phone ref={screen} className="absolute right-0 top-4 w-[214px] sm:w-[240px] lg:w-[262px]">
        <StatusBar />
        <div className="px-5 pt-5">
          <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Thursday 29 October</p>
          <p className="mt-1 font-serif text-[26px] leading-none tracking-tight">Today</p>
          <p className="mt-1.5 text-[12px] leading-snug text-ink-soft" aria-live="polite">
            {caught === 0 ? "Hand Saekhi anything." : `${landed.length} kept, planned around your day.`}
          </p>
        </div>

        <ol className="mt-3 px-3">
          <AnimatePresence initial={false}>
            {today.map((r) => (
              <PlanRow key={r.title} when={r.when} title={r.title} sub={r.sub} />
            ))}
          </AnimatePresence>
        </ol>

        <AnimatePresence>
          {later.length > 0 && (
            <motion.div key="later" initial={{ opacity: 0 }} animate={{ opacity: 1 }} layout className="px-3">
              <p className="mt-2 px-2 text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Coming up</p>
              <ol>
                <AnimatePresence initial={false}>
                  {later.map((r) => (
                    <PlanRow key={r.title} when={r.when} title={r.title} sub={r.sub} />
                  ))}
                </AnimatePresence>
              </ol>
            </motion.div>
          )}
        </AnimatePresence>

        <AnimatePresence>
          {next && (
            <motion.div
              initial={{ opacity: 0, y: 16 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0 }}
              className="absolute inset-x-3 bottom-3 flex items-center justify-between rounded-full bg-primary px-4 py-2 text-[12px] font-semibold text-white sm:bottom-4 sm:py-2.5"
            >
              <span>Next: {next.title}</span>
              <span className="opacity-80">{next.when}</span>
            </motion.div>
          )}
        </AnimatePresence>

        <AnimatePresence>
          {ring && (
            <motion.div
              key="ring"
              initial={{ opacity: 0, y: -24, scale: 0.96 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0 }}
              transition={{ type: "spring", stiffness: 380, damping: 30 }}
              className="absolute inset-x-2 top-8 z-10 [&>div]:bg-white"
            >
              <Notice title="CN quiz at 9" body="In 10 minutes, LT-1." time="08:50" />
            </motion.div>
          )}
        </AnimatePresence>
      </Phone>

      <Doodle
        mood={done ? "calm" : "stressed"}
        look={look}
        className="absolute bottom-6 left-0 z-10 w-[178px] will-change-transform [contain:paint] sm:w-[250px] lg:w-[290px]"
      />

      {/* What arrives, from everywhere. Decoration for a screen reader: the
          list below says the same thing in words. */}
      <div aria-hidden="true">
        {CATCHES.map((c, i) => {
          const flight = flights[c.id];
          return (
            <div key={c.id} className={cn("absolute z-20 w-[156px] sm:w-[176px] lg:w-[184px]", c.place)}>
              <motion.div
                ref={(el: HTMLDivElement | null) => {
                  cards.current[c.id] = el;
                }}
                animate={
                  flight ? { x: flight.x, y: flight.y, scale: 0.25, opacity: 0, rotate: 0 } : { x: 0, y: 0, scale: 1, opacity: 1 }
                }
                transition={{ duration: flight ? 0.55 : 0.4, ease: [0.65, 0, 0.35, 1] }}
              >
                <div
                  className={cn("relative", !flight && "animate-drift")}
                  style={{
                    ["--t" as string]: `${4 + (i % 3)}s`,
                    ["--dx" as string]: i % 2 ? "-6px" : "6px",
                    ["--r" as string]: `${c.tilt}deg`,
                  }}
                >
                  <Scrap c={c} />
                  <AnimatePresence>
                    {kept >= i && !flight && (
                      <motion.span
                        initial={{ scale: 0.6, opacity: 0 }}
                        animate={{ scale: 1, opacity: 1 }}
                        className="absolute -right-2 -top-2 z-10 inline-flex items-center gap-1 rounded-full bg-primary px-2 py-0.5 text-[10px] font-bold text-white shadow-glow"
                      >
                        <Check className="h-3 w-3" strokeWidth={3} /> Kept
                      </motion.span>
                    )}
                  </AnimatePresence>
                </div>
              </motion.div>
            </div>
          );
        })}
      </div>

      <ul className="sr-only">
        {CATCHES.map((c) => (
          <li key={c.id}>
            {c.from}: {c.text}. Kept with one tap, planned as {c.row.title}, {c.row.when}.
          </li>
        ))}
      </ul>

      <button
        type="button"
        onClick={run}
        className={cn(
          "absolute bottom-0 right-6 inline-flex items-center gap-1.5 rounded-full border bg-surface/90 px-3 py-1.5 text-xs text-muted-foreground transition-opacity duration-500 hover:text-foreground sm:right-10",
          done && !reduce ? "opacity-100" : "pointer-events-none opacity-0",
        )}
        tabIndex={done && !reduce ? 0 : -1}
      >
        <RotateCcw className="h-3.5 w-3.5" /> Play it again
      </button>
    </div>
  );
}

/** The bottom edge of a page torn off a notice board. */
const TORN = `polygon(0 0, 100% 0, 100% 90%, ${Array.from({ length: 11 }, (_, i) => `${100 - (i + 1) * 9}% ${i % 2 ? 90 : 100}%`).join(", ")}, 0 92%)`;

/** Each thing arrives looking like what it is: a bubble, an email, a screenshot, a torn notice. */
function Scrap({ c }: { c: Catch }) {
  const Icon = c.icon;
  const label = (tone: string) => (
    <p className={cn("flex items-center gap-1.5 text-[10.5px] font-semibold", tone)}>
      <Icon className="h-3.5 w-3.5" strokeWidth={2.2} />
      {c.from}
    </p>
  );
  const words = <p className="mt-1 text-[12.5px] leading-snug text-foreground lg:text-[13px]">{c.text}</p>;
  const shell: Record<Kind, ReactNode> = {
    voice: (
      <div className="rounded-2xl rounded-bl-sm border border-chaos-rose/30 bg-surface px-3 py-2.5 shadow-card">
        {label("text-chaos-rose")}
        <div className="mt-1.5 flex h-4 items-end gap-[3px]" aria-hidden="true">
          {[5, 9, 14, 8, 12, 16, 7, 11, 6, 13, 9, 5].map((h, k) => (
            <span key={k} className="w-[3px] rounded-full bg-chaos-rose/60" style={{ height: h }} />
          ))}
        </div>
        {words}
      </div>
    ),
    chat: (
      <div className="rounded-2xl rounded-tl-sm border border-chaos-mint/30 bg-chat px-3 py-2.5 shadow-card">
        {label("text-chaos-mint")}
        {words}
        <p className="mt-1 text-right text-[9.5px] text-muted-foreground">11:42 pm</p>
      </div>
    ),
    shot: (
      <div className="rounded-xl border-[3px] border-foreground/80 bg-surface p-2.5 shadow-card">
        <div className="mb-1.5 flex items-center justify-between" aria-hidden="true">
          <span className="h-1 w-6 rounded-full bg-foreground/40" />
          <span className="h-1 w-3 rounded-full bg-foreground/40" />
        </div>
        {label("text-chaos-sky")}
        {words}
      </div>
    ),
    notice: (
      <div className="relative">
        <span aria-hidden="true" className="absolute left-1/2 top-1 z-10 h-3 w-3 -translate-x-1/2 rounded-full bg-chaos-coral shadow" />
        <div className="bg-scrap px-3 pb-5 pt-4 shadow-card" style={{ clipPath: TORN }}>
          {label("text-chaos-amber")}
          {words}
        </div>
      </div>
    ),
    mail: (
      <div className="overflow-hidden rounded-lg border bg-surface shadow-card">
        <div className="h-1.5 bg-[repeating-linear-gradient(135deg,hsl(var(--coral))_0_8px,transparent_8px_14px,hsl(var(--sky))_14px_22px,transparent_22px_28px)]" />
        <div className="px-3 py-2.5">
          {label("text-chaos-coral")}
          {words}
        </div>
      </div>
    ),
    web: (
      <div className="overflow-hidden rounded-lg border bg-surface shadow-card">
        <div className="flex items-center gap-1 border-b bg-surface-2 px-2 py-1.5" aria-hidden="true">
          <span className="h-1.5 w-1.5 rounded-full bg-chaos-coral/70" />
          <span className="h-1.5 w-1.5 rounded-full bg-chaos-amber/70" />
          <span className="h-1.5 w-1.5 rounded-full bg-chaos-mint/70" />
        </div>
        <div className="px-3 py-2.5">
          {label("text-chaos-violet")}
          {words}
        </div>
      </div>
    ),
  };
  return shell[c.kind];
}

function PlanRow({ when, title, sub }: { when: string; title: string; sub: string }) {
  return (
    <motion.li
      layout="position"
      initial={{ opacity: 0, scale: 0.92, backgroundColor: "hsla(228, 59%, 49%, 0.16)" }}
      animate={{ opacity: 1, scale: 1, backgroundColor: "hsla(228, 59%, 49%, 0)" }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.5, ease: [0.22, 1, 0.36, 1], backgroundColor: { duration: 1.6 } }}
      className="flex items-start gap-2.5 rounded-xl px-2 py-1 sm:gap-3 sm:py-1.5 lg:py-2"
    >
      <span className="w-9 shrink-0 pt-px text-[11.5px] font-semibold tabular-nums text-primary sm:w-10 sm:text-[12px]">{when}</span>
      <span className="min-w-0 border-l border-ink-line pl-2.5 sm:pl-3">
        <span className="block truncate text-[12.5px] font-medium leading-tight sm:text-[13.5px]">{title}</span>
        <span className="hidden truncate text-[11px] text-ink-soft sm:block">{sub}</span>
      </span>
    </motion.li>
  );
}
