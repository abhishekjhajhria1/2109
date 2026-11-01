import { useCallback, useEffect, useRef, useState } from "react";
import { AnimatePresence, m as motion, useReducedMotion } from "framer-motion";
import { Check, Flag, RotateCcw, Search, Sparkles } from "lucide-react";
import { AppNav, Phone, StatusBar } from "./Phone";
import { Notice } from "./Screens";
import { cn } from "@/lib/utils";

/**
 * The headline, acted out (the owner, 30 Oct 2026: "Your AI that turns a goal
 * into a plan, and a plan into progress"). A student searches the roadmaps
 * for CAT, follows CAT Quant, and the road is laid in the order each step
 * builds on the last; today's step lands in today's plan beside the rest of
 * the day, says why it is there, rings at the hour the student chose, and is
 * learned. Beside the phone the student walks the road a milestone at a time
 * toward the flag. Every screen is Live in the beta: the 83 roadmaps and their
 * search (ADR-0055, ADR-0140), the Path, a plan for today, the nudge at a
 * routine's hour, and recall. The roadmaps, their blurbs and sizes and CAT
 * Quant's first steps are the real ones (content/), and "41 concepts stand on
 * it" is the core's own sentence (Session::lead) with CAT Quant's real count.
 */

const ROADMAPS = [
  { name: "GMAT Focus", blurb: "Quant reasoning, no geometry", n: 41 },
  { name: "CAT Quant", blurb: "Arithmetic-heavy, no data sufficiency", n: 48 },
  { name: "Data analyst", blurb: "Turns a business question into an honest number", n: 34 },
  { name: "Civil engineering", blurb: "Structures, concrete, soils and roads", n: 34 },
  { name: "Cloud and AWS", blurb: "Renting computers without renting a surprise", n: 7 },
  { name: "Speaking to a room", blurb: "Being understood by people who cannot re-read you", n: 7 },
];
const GOAL = "CAT Quant";
const ROAD = ["Integers", "Factors and multiples", "Prime numbers", "Prime factorisation", "GCD and LCM", "Divisibility rules"];
const TODAY = [
  { when: "09:00", title: "CN quiz", sub: "LT-1 · from WhatsApp" },
  { when: "16:00", title: "Guest lecture", sub: "LT-2 · from a notice" },
  { when: "18:00", title: "Integers", sub: "About 20 minutes · CAT Quant", road: true },
  { when: "18:25", title: "Six cards", sub: "About 3 minutes" },
  { when: "19:00", title: "Call Mum", sub: "Said aloud" },
];

/** What is typed into the search, step by step, and when each step happens. */
const QUERY = ["", "C", "CA", "CAT"];
const AT = [0, 900, 1150, 1400, 2100, 3000, 5000, 5900, 7600, 9600];
const STEP = { followed: 4, road: 5, today: 6, why: 7, ring: 8, progress: 9 } as const;

/* The road beside the phone, in a 200 x 600 box stretched to fit: the student
   starts at the foot and walks from milestone to milestone toward the flag. */
const VW = 200;
const VH = 600;
const P: [number, number][] = [
  [40, 572],
  [124, 452],
  [30, 306],
  [128, 168],
  [22, 44],
];
const SEGMENTS = P.slice(0, -1).map(([x1, y1], i) => {
  const [x2, y2] = P[i + 1];
  return `M${x1} ${y1} C${x1} ${y1 - 78} ${x2} ${y2 + 78} ${x2} ${y2}`;
});
const MILESTONES = [
  { at: 1, show: STEP.road, title: "The road", sub: "48 steps, in order", side: "left" },
  { at: 2, show: STEP.today, title: "Today's step", sub: "6 pm, 20 minutes", side: "right" },
  { at: 3, show: STEP.progress, title: "A step closer", sub: "Integers, learned", side: "left" },
] as const;

const pct = ([x, y]: [number, number]) => ({ left: `${(x / VW) * 100}%`, top: `${(y / VH) * 100}%` });
const ease = (t: number) => (t < 0.5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2);

function words(name: string, q: string) {
  return !q || name.split(" ").some((w) => w.toLowerCase().startsWith(q.toLowerCase()));
}

export function GoalToPlan({ onDone }: { onDone?: (done: boolean) => void }) {
  const reduce = useReducedMotion();
  const [step, setStep] = useState(0);
  const [walking, setWalking] = useState(false);
  const timers = useRef<number[]>([]);
  const segs = useRef<(SVGPathElement | null)[]>([]);
  const walker = useRef<HTMLDivElement>(null);
  const reached = useRef(0);

  const clear = () => {
    timers.current.forEach((t) => window.clearTimeout(t));
    timers.current = [];
  };

  const run = useCallback(() => {
    clear();
    if (reduce) {
      setStep(STEP.progress);
      return;
    }
    setStep(0);
    AT.forEach((ms, i) => i > 0 && timers.current.push(window.setTimeout(() => setStep(i), ms)));
  }, [reduce]);

  // Start the first time it is properly in view, as the hero's other show did.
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

  const done = step >= STEP.progress;
  useEffect(() => onDone?.(done), [done, onDone]);

  // Which milestone the student has reached, and the walk to it along the road.
  const milestone = step >= STEP.progress ? 3 : step >= STEP.today ? 2 : step >= STEP.road ? 1 : 0;
  useEffect(() => {
    const el = walker.current;
    const from = reached.current;
    if (!el || milestone === from) return;
    // Moved by transform alone, from where it stands at the foot of the road,
    // so a slow phone only recomposites a layer instead of laying out the hero.
    const box = el.parentElement!.getBoundingClientRect();
    const place = (pos: number) => {
      const k = Math.min(Math.floor(pos), SEGMENTS.length - 1);
      const path = segs.current[k];
      if (!path) return;
      const pt = path.getPointAtLength((pos - k) * path.getTotalLength());
      const dx = ((pt.x - P[0][0]) / VW) * box.width;
      const dy = ((pt.y - P[0][1]) / VH) * box.height;
      el.style.transform = `translate3d(${dx.toFixed(1)}px, ${dy.toFixed(1)}px, 0) translate(-50%, -50%)`;
    };
    if (reduce || milestone < from) {
      place(milestone);
      reached.current = milestone;
      return;
    }
    let raf = 0;
    const start = performance.now();
    const dur = 1100 * (milestone - from);
    setWalking(true);
    const tick = (now: number) => {
      const t = Math.min(1, (now - start) / dur);
      place(from + ease(t) * (milestone - from));
      if (t < 1) raf = requestAnimationFrame(tick);
      else {
        reached.current = milestone;
        setWalking(false);
      }
    };
    raf = requestAnimationFrame(tick);
    return () => {
      cancelAnimationFrame(raf);
      reached.current = milestone;
      setWalking(false);
    };
  }, [milestone, reduce]);

  const query = QUERY[Math.min(step, 3)];
  const followed = step >= STEP.followed;
  const screen = step >= STEP.progress ? "progress" : step >= STEP.today ? "today" : step >= STEP.road ? "road" : "pick";

  return (
    <div ref={stage} className="relative mx-auto h-[600px] w-full max-w-[400px] sm:max-w-[520px] lg:h-[640px] lg:max-w-[560px]">

      {/* The road to the goal, walked a milestone at a time. */}
      <div aria-hidden="true" className="absolute bottom-2 left-0 top-2 w-[52%] sm:w-[50%]">
        <svg viewBox={`0 0 ${VW} ${VH}`} preserveAspectRatio="none" className="absolute inset-0 h-full w-full overflow-visible">
          {SEGMENTS.map((d, i) => (
            <g key={d}>
              {/* The road: a faint trail until a goal is followed, then laid. */}
              <path
                d={d}
                fill="none"
                stroke="hsl(var(--primary) / 0.07)"
                strokeWidth={16}
                strokeLinecap="round"
                vectorEffect="non-scaling-stroke"
                className="transition-opacity duration-700"
                style={{ opacity: followed ? 1 : 0.35, transitionDelay: followed ? `${i * 160}ms` : "0ms" }}
              />
              <path d={d} fill="none" stroke="hsl(var(--primary) / 0.3)" strokeWidth={1.4} strokeDasharray="2 7" strokeLinecap="round" vectorEffect="non-scaling-stroke" />
              {/* The part already walked. */}
              <path
                ref={(el) => {
                  segs.current[i] = el;
                }}
                d={d}
                fill="none"
                stroke="hsl(var(--primary))"
                strokeWidth={3}
                strokeLinecap="round"
                vectorEffect="non-scaling-stroke"
                className="transition-opacity duration-1000 ease-out"
                style={{ opacity: milestone > i ? 1 : 0 }}
              />
            </g>
          ))}
        </svg>

        {/* The flag: the goal, at the top of the road. */}
        <div className="absolute -translate-x-[18px] -translate-y-1/2" style={pct(P[4])}>
          <div className="liquid flex items-center gap-2 whitespace-nowrap rounded-full py-1.5 pl-1.5 pr-3.5">
            <span className="grid h-7 w-7 place-items-center rounded-full bg-sun text-white shadow-[0_4px_12px_-4px_hsl(var(--sun))]">
              <Flag className="h-3.5 w-3.5" strokeWidth={2.2} />
            </span>
            <span>
              <span className="block text-[13px] font-semibold leading-none">{GOAL}</span>
              <span className="block pt-0.5 text-[11px] leading-none text-muted-foreground">your goal</span>
            </span>
          </div>
        </div>

        {MILESTONES.map((s) => {
          const on = step >= s.show;
          return (
            <div key={s.title} className="absolute" style={pct(P[s.at])}>
              <span
                className={cn(
                  "absolute h-3.5 w-3.5 -translate-x-1/2 -translate-y-1/2 rounded-full border-2 transition-colors duration-500",
                  on ? "border-primary bg-primary shadow-[0_0_0_5px_hsl(var(--primary)/0.14)]" : "border-primary/25 bg-background",
                )}
              />
              <div
                className={cn(
                  "absolute top-0 -translate-y-1/2 transition-[opacity,transform] duration-500",
                  s.side === "left" ? "right-4 w-[7.5rem] text-right" : "left-4 [&>p]:whitespace-nowrap",
                  on ? "opacity-100" : "translate-y-[-30%] opacity-0",
                )}
              >
                <p className="text-[13.5px] font-semibold leading-none">{s.title}</p>
                <p className="pt-1 text-[12px] leading-tight text-muted-foreground">{s.sub}</p>
              </div>
            </div>
          );
        })}

        {/* You, on the road: a point of light that walks from milestone to milestone. */}
        <div ref={walker} className="absolute z-10 will-change-transform" style={{ ...pct(P[0]), transform: "translate(-50%, -50%)" }}>
          <span className={cn("relative block h-[18px] w-[18px] rounded-full border-[3px] border-white bg-primary shadow-[0_0_0_6px_hsl(var(--primary)/0.16),0_6px_14px_-4px_hsl(var(--primary)/0.7)]", walking && "scale-110")} />
          <span className="absolute left-1/2 top-full mt-1.5 -translate-x-1/2 rounded-full bg-navy px-2 py-0.5 text-[10px] font-semibold text-white">you</span>
        </div>
      </div>

      <Phone className="absolute right-0 top-4 w-[214px] sm:w-[240px] lg:w-[262px]">
        <AnimatePresence initial={false}>
          <motion.div
            key={screen}
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={{ duration: 0.38, ease: [0.22, 1, 0.36, 1] }}
            className="absolute inset-0"
          >
            <StatusBar />
            {screen === "pick" && <Pick query={query} followed={followed} />}
            {screen === "road" && <RoadScreen />}
            {screen === "today" && <Today why={step >= STEP.why} />}
            {screen === "progress" && <Progress />}
          </motion.div>
        </AnimatePresence>
        {screen !== "pick" && <AppNav active={screen === "today" ? "today" : "path"} />}

        <AnimatePresence>
          {step === STEP.ring && (
            <motion.div
              key="ring"
              initial={{ opacity: 0, y: -24, scale: 0.96 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: -12 }}
              transition={{ type: "spring", stiffness: 380, damping: 30 }}
              className="absolute inset-x-2 top-8 z-10 [&>div]:bg-white"
            >
              <Notice title="Time for Integers" body="About 20 minutes, then six cards." time="18:00" />
            </motion.div>
          )}
        </AnimatePresence>
      </Phone>

      <p className="sr-only" aria-live="polite">
        {done
          ? "CAT Quant followed. The road starts at Integers; today it is planned for 6 pm beside the rest of the day, and once learned, Factors and multiples is next."
          : ""}
      </p>

      <button
        type="button"
        onClick={run}
        className={cn(
          "liquid absolute bottom-0 right-6 inline-flex items-center gap-1.5 rounded-full px-3 py-1.5 text-xs text-muted-foreground transition-opacity duration-500 hover:text-foreground sm:right-10",
          done && !reduce ? "opacity-100" : "pointer-events-none opacity-0",
        )}
        tabIndex={done && !reduce ? 0 : -1}
      >
        <RotateCcw className="h-3.5 w-3.5" /> Play it again
      </button>
    </div>
  );
}

function Head({ eyebrow, title, sub }: { eyebrow: string; title: string; sub?: string }) {
  return (
    <div className="px-5 pt-5">
      <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">{eyebrow}</p>
      <p className="mt-1 font-serif text-[24px] leading-none tracking-tight">{title}</p>
      {sub && <p className="mt-1.5 text-[11.5px] leading-snug text-ink-soft">{sub}</p>}
    </div>
  );
}

/** The roadmap picker: a search the core answers, and every row a toggle. */
function Pick({ query, followed }: { query: string; followed: boolean }) {
  const rows = ROADMAPS.filter((r) => words(r.name, query));
  return (
    <>
      <Head eyebrow="Roadmaps" title="Choose a road" />
      <div className="mx-4 mt-3 flex items-center gap-2 rounded-xl bg-white px-3 py-2 text-[12.5px] shadow-[0_4px_14px_-10px_rgb(0_0_0/0.5)]">
        <Search className="h-3.5 w-3.5 text-ink-soft" aria-hidden="true" />
        {query ? (
          <span className="font-medium">
            {query}
            <span className="ml-px inline-block h-3.5 w-px animate-pulse bg-primary align-middle" />
          </span>
        ) : (
          <span className="text-ink-soft">Search 83 roadmaps</span>
        )}
      </div>
      <ol className="mt-2 px-2">
        <AnimatePresence initial={false}>
          {rows.map((r) => {
            const on = followed && r.name === GOAL;
            return (
              <motion.li
                key={r.name}
                layout
                initial={{ opacity: 0 }}
                animate={{ opacity: 1, backgroundColor: on ? "hsla(228, 59%, 49%, 0.1)" : "hsla(228, 59%, 49%, 0)" }}
                exit={{ opacity: 0, transition: { duration: 0.15 } }}
                transition={{ duration: 0.3 }}
                className="flex items-center gap-2.5 rounded-xl px-3 py-2"
              >
                <span
                  className={cn(
                    "grid h-5 w-5 shrink-0 place-items-center rounded-full border-[1.5px] transition-colors duration-300",
                    on ? "border-primary bg-primary text-white" : "border-ink/25",
                  )}
                >
                  {on && <Check className="h-3 w-3" strokeWidth={3} />}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block truncate text-[13px] font-semibold leading-tight">{r.name}</span>
                  <span className="block truncate text-[10.5px] leading-snug text-ink-soft">{r.blurb}</span>
                </span>
                <span className={cn("shrink-0 text-[10.5px] tabular-nums", on ? "font-semibold text-ink" : "text-ink-soft")}>
                  {on ? "Following" : r.n}
                </span>
              </motion.li>
            );
          })}
        </AnimatePresence>
      </ol>
      <AnimatePresence>
        {followed && (
          <motion.p
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            className="absolute inset-x-3 bottom-3 rounded-full bg-ink px-4 py-2 text-center text-[11.5px] font-semibold text-white"
          >
            Following CAT Quant
          </motion.p>
        )}
      </AnimatePresence>
    </>
  );
}

/** The Path: the road in the order each step builds on the last. */
function Road({ learned }: { learned?: boolean }) {
  return (
    <ol className="relative mt-4 space-y-1 px-4">
      <span aria-hidden="true" className="absolute bottom-3 left-[29px] top-3 w-px bg-ink/15" />
      {ROAD.map((r, i) => {
        const done = learned && i === 0;
        const next = learned ? i === 1 : i === 0;
        return (
          <motion.li
            key={r}
            initial={learned ? false : { opacity: 0, x: 14 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ delay: learned ? 0 : 0.15 + i * 0.12, duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
            className={cn("relative flex items-center gap-3 rounded-xl px-2 py-1.5", next && "bg-white shadow-[0_6px_16px_-12px_rgb(0_0_0/0.5)]")}
          >
            <span
              className={cn(
                "relative grid h-[22px] w-[22px] shrink-0 place-items-center rounded-full text-[10px] font-bold tabular-nums",
                done ? "bg-[hsl(141_40%_38%)] text-white" : next ? "bg-primary text-white" : "border border-ink/20 bg-paper text-ink-soft",
              )}
            >
              {done ? <Check className="h-3 w-3" strokeWidth={3} /> : i + 1}
            </span>
            <span className="min-w-0 flex-1">
              <span className={cn("block truncate text-[12.5px] leading-tight", next || done ? "font-semibold" : "text-ink/80")}>{r}</span>
              {done && <span className="block text-[10.5px] text-ink-soft">Learned · back on Sunday</span>}
              {next && <span className="block text-[10.5px] font-medium text-primary">{learned ? "Next · tomorrow, 6 pm" : "Next · opens 41"}</span>}
            </span>
          </motion.li>
        );
      })}
    </ol>
  );
}

/** Today: the road's step for today, in among everything else the day holds. */
function Today({ why }: { why: boolean }) {
  return (
    <>
      <Head eyebrow="Thursday 29 October" title="Today" sub="Planned around your 6 pm hour." />
      <ol className="mt-3 px-3">
        {TODAY.map((t, i) => (
          <motion.li
            key={t.title}
            layout="position"
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ delay: 0.1 + i * 0.13, duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
            className={cn("rounded-xl px-2 py-1.5", t.road && "bg-white shadow-[0_6px_16px_-12px_rgb(0_0_0/0.5)]")}
          >
            <div className="flex items-start gap-2.5">
              <span className={cn("w-9 shrink-0 pt-px text-[11.5px] font-semibold tabular-nums", t.road ? "text-primary" : "text-ink-soft")}>
                {t.when}
              </span>
              <span className="min-w-0 border-l border-ink-line pl-2.5">
                <span className="block truncate text-[12.5px] font-semibold leading-tight">{t.title}</span>
                <span className="block truncate text-[10.5px] text-ink-soft">{t.sub}</span>
              </span>
            </div>
            {/* The reason fades in; the rows below slide down by transform
                (layout="position"), so nothing animates a height. */}
            {t.road && why && (
              <motion.p
                initial={{ opacity: 0, y: -4, scale: 0.97 }}
                animate={{ opacity: 1, y: 0, scale: 1 }}
                transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
                className="ml-[46px] text-[10.5px] leading-snug text-ink"
              >
                <span className="mt-1.5 flex gap-1.5 rounded-lg bg-primary/10 px-2 py-1.5">
                  <Sparkles className="mt-px h-3 w-3 shrink-0 text-primary" aria-hidden="true" />
                  <span>Integers next: 41 concepts stand on it.</span>
                </span>
              </motion.p>
            )}
          </motion.li>
        ))}
      </ol>
    </>
  );
}

/** A day later on the road: the first step learned, the next one planned. */
function Progress() {
  return (
    <>
      <Head eyebrow="Your road" title={GOAL} sub="Integers is learned. It comes back on Sunday, just before you'd forget it." />
      <Road learned />
    </>
  );
}

/** The road as it is first laid, under its heading. */
function RoadScreen() {
  return (
    <>
      <Head eyebrow="Your road" title={GOAL} sub="48 steps, each building on the last." />
      <Road />
    </>
  );
}
