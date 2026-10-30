import { useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import { AnimatePresence, m } from "framer-motion";
import { ArrowUp, Check, RotateCcw, ShieldCheck } from "lucide-react";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Status } from "@/components/ui/badge";
import { Phone, StatusBar } from "@/components/site/Phone";
import { Reveal } from "@/components/site/Reveal";
import { cn } from "@/lib/utils";

/*
 * What we're building now: Saekhi Horizon, the AI in the cloud (the owner,
 * 30 Oct 2026, who chose the name: "we are
 * going for pre seed round and we are developing it now so instead of coming
 * show what works now and on what we are working (the cloud ai)"). A preview
 * of the design, said to be one: a goal in the reader's own words becomes a
 * draft road, the engine checks it against their week before it is kept
 * (dec-core-decides-ai-words), and a step they are stuck on is explained
 * another way. Nothing here is in the app yet, and the page says so.
 */

const ASK = "I want to crack CAT next November. I only get evenings after college, and Sundays.";
const ASK2 = "Explain percentages another way?";

const DOES = [
  "Any goal in your own words: an exam, a job, a skill, or something no roadmap covers",
  "A road reshaped around your routine, and around where you're stuck",
  "Answers in depth, with an example from your own life",
  "Off until you turn it on. It gets a short brief, never your notes",
];

/** The script: what is on screen from each step on, and when each step happens. */
const AT = [0, 700, 2600, 3100, 4500, 5900, 7000, 7900, 9400, 11000, 11500, 12900];
const S = { typing: 1, sent: 2, dots: 3, road: 4, checked: 5, buttons: 6, kept: 7, typing2: 8, sent2: 9, dots2: 10, explained: 11 } as const;

export function CloudPreview() {
  const [step, setStep] = useState(0);
  const [typed, setTyped] = useState("");
  const timers = useRef<number[]>([]);
  const stage = useRef<HTMLDivElement>(null);
  const reduce = useRef(false);

  const clear = () => {
    timers.current.forEach((t) => window.clearTimeout(t));
    timers.current = [];
  };

  const type = (text: string, from: number, over: number) => {
    const per = over / text.length;
    for (let i = 1; i <= text.length; i++) timers.current.push(window.setTimeout(() => setTyped(text.slice(0, i)), from + i * per));
  };

  const run = useCallback(() => {
    clear();
    if (reduce.current) {
      setStep(S.explained);
      setTyped("");
      return;
    }
    setStep(0);
    setTyped("");
    AT.forEach((ms, i) => i > 0 && timers.current.push(window.setTimeout(() => setStep(i), ms)));
    type(ASK, AT[S.typing], AT[S.sent] - AT[S.typing] - 250);
    timers.current.push(window.setTimeout(() => setTyped(""), AT[S.sent]));
    type(ASK2, AT[S.typing2], AT[S.sent2] - AT[S.typing2] - 250);
    timers.current.push(window.setTimeout(() => setTyped(""), AT[S.sent2]));
  }, []);

  useEffect(() => {
    reduce.current = matchMedia("(prefers-reduced-motion: reduce)").matches;
    const el = stage.current;
    if (!el) return;
    const io = new IntersectionObserver(
      ([e]) => {
        if (!e.isIntersecting) return;
        io.disconnect();
        run();
      },
      { threshold: 0.5 },
    );
    io.observe(el);
    return () => {
      io.disconnect();
      clear();
    };
  }, [run]);

  const done = step >= S.explained;

  return (
    <div className="mt-20 grid items-center gap-12 rounded-[2rem] border border-coming/30 bg-[radial-gradient(70%_60%_at_80%_40%,hsl(var(--coming)/0.12),transparent_70%)] p-6 md:p-12 lg:mt-28 lg:grid-cols-[minmax(0,1fr)_auto] lg:gap-20">
      <Reveal>
        <p className="flex flex-wrap items-center gap-3">
          <Status state="building" />
          <span className="eyebrow inline-flex items-center gap-2"><HorizonMark className="h-4 w-4" /> Saekhi Horizon</span>
        </p>
        <h3 className="mt-5 max-w-xl font-display text-3xl font-bold leading-tight md:text-5xl">
          Tell Horizon your goal, the way you'd tell a friend.
        </h3>
        <p className="lede mt-5 max-w-xl">
          The AI on your phone keeps today. Horizon, in the cloud, looks further ahead: say what you want and how your weeks
          really go, and it drafts the road. Saekhi's engine checks every step against your week before you keep it. Stuck on
          a step? Ask Horizon, and it explains it another way.
        </p>
        <ul className="mt-7 space-y-3">
          {DOES.map((d) => (
            <li key={d} className="flex gap-3 leading-snug">
              <HorizonMark className="mt-0.5 h-4 w-4 shrink-0 text-coming" />
              {d}
            </li>
          ))}
        </ul>
        <p className="mt-7 text-sm text-muted-foreground">A preview of the design we're building. It is not in the app yet.</p>
      </Reveal>

      <div ref={stage} className="relative mx-auto w-[280px] pb-12 sm:w-[300px]">
        <div aria-hidden="true" className="absolute -inset-12 -z-10 bg-[radial-gradient(closest-side,hsl(var(--coming)/0.28),transparent)]" />
        <Phone>
          <div className="flex h-full flex-col bg-paper">
            <StatusBar time="20:14" />
            <div className="flex items-center justify-between border-b border-ink/10 px-4 pb-2.5 pt-3">
              <p className="font-serif text-[19px] leading-none">Ask Saekhi</p>
              <span className="inline-flex items-center gap-1 rounded-full bg-[hsl(44_100%_27%/0.1)] px-2 py-0.5 text-[9.5px] font-semibold text-[hsl(44_100%_27%)]">
                <HorizonMark className="h-3 w-3" /> Horizon · on
              </span>
            </div>

            {/* The conversation, anchored to the bottom so older lines leave by the top. */}
            <div className="flex min-h-0 flex-1 flex-col justify-end gap-2 overflow-hidden px-3 pb-2" aria-live="polite">
              <AnimatePresence initial={false}>
                {step >= S.sent && (
                  <Bubble key="ask" me>
                    {ASK}
                  </Bubble>
                )}
                {step === S.dots && <Dots key="dots" />}
                {step >= S.road && (
                  <Card key="road">
                    <p className="text-[10px] font-semibold uppercase tracking-[0.12em] text-ink-soft">A road for you</p>
                    <p className="mt-1 font-serif text-[16px] leading-tight">CAT Quant · 48 steps</p>
                    <ul className="mt-2 space-y-1 text-[11px] leading-snug">
                      <li>Weekdays 6:00 to 6:40 pm, Sundays an hour</li>
                      <li>Arithmetic first: most of the paper, and the rest stands on it</li>
                      <li>About 12 weeks for the road, then the summer for mocks</li>
                    </ul>
                    <AnimatePresence>
                      {step >= S.checked && (
                        <m.p
                          initial={{ opacity: 0, y: -4 }}
                          animate={{ opacity: 1, y: 0 }}
                          className="text-[10.5px] leading-snug text-[hsl(151_89%_17%)]"
                        >
                          <span className="mt-2 flex gap-1.5 rounded-lg bg-[hsl(151_60%_40%/0.1)] px-2 py-1.5">
                            <ShieldCheck className="mt-px h-3 w-3 shrink-0" aria-hidden="true" />
                            Checked against your week: Thursday has a quiz, so Thursday is lighter.
                          </span>
                        </m.p>
                      )}
                    </AnimatePresence>
                    <AnimatePresence>
                      {step >= S.buttons && (
                        <m.div initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} className="mt-2.5 flex gap-1.5">
                          <span
                            className={cn(
                              "flex flex-1 items-center justify-center gap-1 rounded-full py-1.5 text-[11px] font-semibold text-white transition-[background-color,transform] duration-200",
                              step >= S.kept ? "scale-[0.97] bg-[hsl(151_60%_30%)]" : "bg-primary",
                            )}
                          >
                            {step >= S.kept ? (
                              <>
                                <Check className="h-3 w-3" strokeWidth={3} aria-hidden="true" /> Kept
                              </>
                            ) : (
                              "Keep this road"
                            )}
                          </span>
                          <span className="flex-1 rounded-full border border-ink/15 py-1.5 text-center text-[11px] font-semibold">
                            Change it
                          </span>
                        </m.div>
                      )}
                    </AnimatePresence>
                  </Card>
                )}
                {step >= S.kept && (
                  <m.p key="kept" initial={{ opacity: 0 }} animate={{ opacity: 1 }} className="text-center text-[10px] text-ink-soft">
                    First step, Integers: today at 6 pm.
                  </m.p>
                )}
                {step >= S.sent2 && (
                  <Bubble key="ask2" me>
                    {ASK2}
                  </Bubble>
                )}
                {step === S.dots2 && <Dots key="dots2" />}
                {step >= S.explained && (
                  <Card key="explain">
                    <p className="text-[11.5px] leading-snug">
                      Say a shirt costs ₹100. Up 20%, it's ₹120. Down 20% from there, it's ₹96, not ₹100: the second 20% is
                      of a bigger number.
                    </p>
                    <p className="mt-1.5 text-[10.5px] text-ink-soft">So two changes never cancel. Want a card for it?</p>
                  </Card>
                )}
              </AnimatePresence>
            </div>

            <div className="mx-3 mb-4 flex items-center gap-2 rounded-full bg-white px-3 py-2 shadow-[0_4px_14px_-10px_rgb(0_0_0/0.5)]">
              <span className={cn("min-w-0 flex-1 truncate text-[11.5px]", typed ? "text-ink" : "text-ink-soft")}>
                {typed || "Tell Saekhi what you want"}
                {typed && <span className="ml-px inline-block h-3 w-px animate-pulse bg-primary align-middle" />}
              </span>
              <span className={cn("grid h-6 w-6 place-items-center rounded-full text-white transition-colors", typed ? "bg-primary" : "bg-ink/20")}>
                <ArrowUp className="h-3.5 w-3.5" aria-hidden="true" />
              </span>
            </div>
          </div>
        </Phone>
        <button
          type="button"
          onClick={run}
          className={cn(
            "absolute bottom-0 left-1/2 inline-flex -translate-x-1/2 items-center gap-1.5 rounded-full border bg-surface/90 px-3 py-1.5 text-xs text-muted-foreground transition-opacity duration-500 hover:text-foreground",
            done ? "opacity-100" : "pointer-events-none opacity-0",
          )}
          tabIndex={done ? 0 : -1}
        >
          <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" /> Play it again
        </button>
      </div>
    </div>
  );
}

function Bubble({ children, me }: { children: ReactNode; me?: boolean }) {
  return (
    <m.div
      layout="position"
      initial={{ opacity: 0, y: 10, scale: 0.97 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      transition={{ type: "spring", stiffness: 420, damping: 32 }}
      className={cn(
        "max-w-[86%] rounded-2xl px-3 py-2 text-[11.5px] leading-snug",
        me ? "self-end rounded-br-md bg-primary text-white" : "self-start rounded-bl-md bg-white",
      )}
    >
      {children}
    </m.div>
  );
}

function Card({ children }: { children: ReactNode }) {
  return (
    <m.div
      layout="position"
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ type: "spring", stiffness: 380, damping: 32 }}
      className="max-w-[92%] self-start rounded-2xl rounded-bl-md bg-white px-3 py-2.5 shadow-[0_6px_16px_-12px_rgb(0_0_0/0.5)]"
    >
      {children}
    </m.div>
  );
}

function Dots() {
  return (
    <m.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0, transition: { duration: 0.1 } }}
      className="flex gap-1 self-start rounded-2xl rounded-bl-md bg-white px-3 py-2.5"
    >
      {[0, 1, 2].map((i) => (
        <span key={i} className="h-1.5 w-1.5 animate-bounce rounded-full bg-ink/40" style={{ animationDelay: `${i * 120}ms` }} />
      ))}
    </m.div>
  );
}
