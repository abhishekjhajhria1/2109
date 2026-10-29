import { useCallback, useEffect, useRef, useState } from "react";
import { AnimatePresence, m as motion, useReducedMotion } from "framer-motion";
import { Camera, Check, Globe, Image, Mail, MessageCircle, Mic, RotateCcw, type LucideIcon } from "lucide-react";
import { Phone, StatusBar } from "./Phone";
import { cn } from "@/lib/utils";

/**
 * The headline, shown: six things arrive from six places, each is kept with
 * one tap, and each lands in today's plan at its own time. Every step is Live
 * in the beta - share, screenshot, photo and voice; dates and places found in
 * what is kept (ADR-0111); a plan for today.
 */
type Catch = {
  id: string;
  from: string;
  icon: LucideIcon;
  tone: string;
  text: string;
  place: string;
  row: { when: string; title: string; sub: string; at: number; later?: boolean };
};

const CATCHES: Catch[] = [
  {
    id: "mum",
    from: "Said aloud",
    icon: Mic,
    tone: "text-chaos-rose",
    text: "“Remind me to call Mum at 6”",
    place: "left-0 top-[4%] lg:-left-[10%] lg:top-[5%]",
    row: { when: "18:00", title: "Call Mum", sub: "Said aloud", at: 1800 },
  },
  {
    id: "quiz",
    from: "WhatsApp · CSE ’27",
    icon: MessageCircle,
    tone: "text-chaos-mint",
    text: "CN quiz shifted to Thursday 9 am, LT-1",
    place: "right-0 top-[15%] lg:-right-[8%] lg:top-[16%]",
    row: { when: "09:00", title: "CN quiz", sub: "LT-1 · WhatsApp", at: 900 },
  },
  {
    id: "lab",
    from: "Screenshot",
    icon: Image,
    tone: "text-chaos-sky",
    text: "Lab record submission: Friday, 5 pm",
    place: "left-0 top-[36%] lg:-left-[14%] lg:top-[38%]",
    row: { when: "Fri", title: "Lab record", sub: "5 pm · screenshot", at: 10_000, later: true },
  },
  {
    id: "talk",
    from: "Photo of a notice",
    icon: Camera,
    tone: "text-chaos-amber",
    text: "Guest lecture today, 4 pm, LT-2",
    place: "right-0 top-[50%] lg:-right-[12%] lg:top-[48%]",
    row: { when: "16:00", title: "Guest lecture", sub: "LT-2 · notice photo", at: 1600 },
  },
  {
    id: "sac",
    from: "Gmail · Placement cell",
    icon: Mail,
    tone: "text-chaos-coral",
    text: "Day 1 shortlist: report to SAC by 11 am",
    place: "left-0 top-[70%] lg:-left-[6%] lg:top-[70%]",
    row: { when: "11:00", title: "Report to SAC", sub: "Shortlist · Gmail", at: 1100 },
  },
  {
    id: "fee",
    from: "College portal",
    icon: Globe,
    tone: "text-chaos-violet",
    text: "Semester fee due 31 October",
    place: "right-0 top-[84%] lg:-right-[4%] lg:top-[82%]",
    row: { when: "Sat", title: "Semester fee", sub: "Due 31 Oct · portal", at: 20_000, later: true },
  },
];

type Flight = { x: number; y: number };

export function ChaosToPlan() {
  const reduce = useReducedMotion();
  const [caught, setCaught] = useState(0);
  const [kept, setKept] = useState(-1);
  const [flights, setFlights] = useState<Record<string, Flight>>({});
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
    if (reduce) {
      setCaught(CATCHES.length);
      return;
    }
    const at = (ms: number, f: () => void) => timers.current.push(window.setTimeout(f, ms));
    CATCHES.forEach((c, i) => {
      const start = 1100 + i * 900;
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
      { threshold: 0.45 },
    );
    io.observe(el);
    return () => {
      io.disconnect();
      clear();
    };
  }, [run]);

  const landed = CATCHES.slice(0, caught).map((c) => c.row);
  const today = landed.filter((r) => !r.later).sort((a, b) => a.at - b.at);
  const later = landed.filter((r) => r.later).sort((a, b) => a.at - b.at);
  const next = today[0];
  const done = caught === CATCHES.length;

  return (
    <div ref={stage} className="relative mx-auto h-[600px] w-full max-w-[400px] sm:max-w-[460px] lg:h-[640px] lg:max-w-[520px]">
      {/* The glow the plan sits in. */}
      <div aria-hidden="true" className="absolute inset-0 -z-10 bg-aurora blur-2xl" />

      <Phone ref={screen} className="absolute left-1/2 top-6 w-[248px] -translate-x-1/2 lg:w-[284px]">
        <StatusBar />
        <div className="px-5 pt-5">
          <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Thursday 29 October</p>
          <p className="mt-1 font-serif text-[26px] leading-none tracking-tight">
            Today
          </p>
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
              className="absolute inset-x-3 bottom-4 flex items-center justify-between rounded-full bg-primary px-4 py-2.5 text-[12px] font-semibold text-white"
            >
              <span>Next: {next.title}</span>
              <span className="opacity-80">{next.when}</span>
            </motion.div>
          )}
        </AnimatePresence>
      </Phone>

      {/* What arrives, from everywhere. Decoration for a screen reader: the
          list below says the same thing in words. */}
      <div aria-hidden="true">
        {CATCHES.map((c, i) => {
          const flight = flights[c.id];
          const Icon = c.icon;
          return (
            <div key={c.id} className={cn("absolute z-10 w-[184px] lg:w-[208px]", c.place)}>
              <motion.div
                ref={(el: HTMLDivElement | null) => {
                  cards.current[c.id] = el;
                }}
                animate={
                  flight ? { x: flight.x, y: flight.y, scale: 0.25, opacity: 0 } : { x: 0, y: 0, scale: 1, opacity: 1 }
                }
                transition={{ duration: flight ? 0.55 : 0.4, ease: [0.65, 0, 0.35, 1] }}
              >
                <div
                  className="relative animate-drift rounded-2xl border border-white/10 bg-surface-2/95 p-3 shadow-card"
                  style={{
                    ["--t" as string]: `${5 + (i % 3)}s`,
                    ["--dx" as string]: i % 2 ? "-5px" : "5px",
                    ["--r" as string]: `${[-3, 2, 2, -2, -1, 3][i]}deg`,
                  }}
                >
                  <p className={cn("flex items-center gap-1.5 text-[11px] font-semibold", c.tone)}>
                    <Icon className="h-3.5 w-3.5" strokeWidth={2.2} />
                    {c.from}
                  </p>
                  <p className="mt-1 text-[13px] leading-snug text-foreground">{c.text}</p>
                  <AnimatePresence>
                    {kept >= i && !flight && (
                      <motion.span
                        initial={{ scale: 0.6, opacity: 0 }}
                        animate={{ scale: 1, opacity: 1 }}
                        className="absolute -right-2 -top-2 inline-flex items-center gap-1 rounded-full bg-primary px-2 py-0.5 text-[10px] font-bold text-white shadow-glow"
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
          "absolute bottom-0 left-1/2 inline-flex -translate-x-1/2 items-center gap-1.5 rounded-full border bg-surface/80 px-3 py-1.5 text-xs text-muted-foreground transition-opacity duration-500 hover:text-foreground",
          done && !reduce ? "opacity-100" : "pointer-events-none opacity-0",
        )}
        tabIndex={done && !reduce ? 0 : -1}
      >
        <RotateCcw className="h-3.5 w-3.5" /> Play it again
      </button>
    </div>
  );
}

function PlanRow({ when, title, sub }: { when: string; title: string; sub: string }) {
  return (
    <motion.li
      layout
      initial={{ opacity: 0, scale: 0.92, backgroundColor: "hsla(228, 59%, 49%, 0.16)" }}
      animate={{ opacity: 1, scale: 1, backgroundColor: "hsla(228, 59%, 49%, 0)" }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.5, ease: [0.22, 1, 0.36, 1], backgroundColor: { duration: 1.6 } }}
      className="flex items-start gap-3 rounded-xl px-2 py-1.5 lg:py-2"
    >
      <span className="w-10 shrink-0 pt-px text-[12px] font-semibold tabular-nums text-primary">{when}</span>
      <span className="min-w-0 border-l border-ink-line pl-3">
        <span className="block truncate text-[13.5px] font-medium leading-tight">{title}</span>
        <span className="block truncate text-[11px] text-ink-soft">{sub}</span>
      </span>
    </motion.li>
  );
}
