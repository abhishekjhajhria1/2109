import { useEffect, useRef, useState, type MouseEvent, type ReactNode } from "react";
import { AnimatePresence, m } from "framer-motion";
import { BellRing, Check, Flag, MessageCircle, Mic, RefreshCcw, RotateCcw, type LucideIcon } from "lucide-react";
import { AppNav, Phone, StatusBar } from "./Phone";
import { flyGlass } from "./Lens";
import { act } from "@/lib/act";
import { cn } from "@/lib/utils";

/*
 * Try it (the owner, 1 Nov 2026, asked for something in place of the 3D sun
 * that is "interacting elements of mobile app"). Four moments from the app,
 * each one a pane of glass you can use, round the app's own Today screen,
 * which changes as you do:
 *
 * - a message from the class group: "Add to Thursday", from the date and
 *   room Saekhi found in it (ADR-0111);
 * - something said: "Remind me to call Mum at 7" becomes a task (ADR-0116);
 * - the ring at the routine's hour, answered Done or Later from the
 *   notification itself;
 * - a card brought back just before it fades, shown and graded.
 *
 * Each is a flow the beta has today, drawn in the browser; nothing tapped
 * here is kept anywhere. What a tap adds flies into Today as a chip of glass
 * (flyGlass, Lens.tsx), and each pane catches the light as it appears. A line above them runs from "where you are" to
 * "where you're going" - the headline - and every tap moves you along it.
 */

type Ring = "waiting" | "done" | "later";
type Recall = "question" | "answer" | "done";
type Voice = "idle" | "listening" | "done";

const SAID = "Remind me to call Mum at 7";

function Pane({ icon: I, from, children, done, className, delay = 0 }: { icon: LucideIcon; from: string; children: ReactNode; done?: boolean; className?: string; delay?: number }) {
  return (
    <div
      className={cn("liquid glint rounded-[1.4rem] p-4 text-left transition-[transform,box-shadow] duration-500", done ? "opacity-90" : "hover:-translate-y-0.5", className)}
      style={{ ["--glint-delay" as string]: `${0.2 + delay * 0.18}s` }}
    >
      <p className="flex items-center gap-2 text-[11.5px] font-medium text-muted-foreground">
        <span className={cn("grid h-6 w-6 place-items-center rounded-full shadow-[0_1px_2px_rgb(20_24_60/0.1)] transition-colors", done ? "bg-live text-white" : "bg-white/80 text-primary")}>
          {done ? <Check className="h-3.5 w-3.5" strokeWidth={3} /> : <I className="h-3.5 w-3.5" />}
        </span>
        {from}
      </p>
      <div className="mt-2.5">{children}</div>
    </div>
  );
}

function Act({ children, onClick, quiet }: { children: ReactNode; onClick: (e: MouseEvent<HTMLButtonElement>) => void; quiet?: boolean }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={cn(
        "inline-flex min-h-9 items-center justify-center rounded-full px-3.5 text-[13px] font-semibold transition-[background-color,transform] active:scale-[0.97]",
        quiet ? "bg-white/80 text-primary hover:bg-white" : "bg-primary text-white hover:bg-[hsl(228_59%_44%)]",
      )}
    >
      {children}
    </button>
  );
}

function Said({ text }: { text: string }) {
  return (
    <m.p initial={{ opacity: 0, y: 4 }} animate={{ opacity: 1, y: 0 }} className="text-[13px] leading-snug text-foreground/80">
      {text}
    </m.p>
  );
}

export function Playground() {
  const [quiz, setQuiz] = useState(false);
  const [voice, setVoice] = useState<Voice>("idle");
  const [typed, setTyped] = useState("");
  const [ring, setRing] = useState<Ring>("waiting");
  const [recall, setRecall] = useState<Recall>("question");
  const [graded, setGraded] = useState<"again" | "good" | null>(null);
  const timers = useRef<number[]>([]);
  const today = useRef<HTMLOListElement>(null);
  const voicePane = useRef<HTMLDivElement>(null);
  const journey = useRef<HTMLSpanElement>(null);
  // A flight waits for the row it lands on to exist: set on a tap, flown after the render.
  const flight = useRef<{ from: Element | DOMRect; row?: string; label: string } | null>(null);

  useEffect(() => () => timers.current.forEach(window.clearTimeout), []);
  useEffect(() => {
    const f = flight.current;
    if (!f) return;
    flight.current = null;
    const to = f.row ? today.current?.querySelector(`[data-row="${f.row}"]`) : journey.current;
    flyGlass(f.from, to ?? null, f.label);
    act({ kind: "caught", label: f.label });
  });
  const send = (e: MouseEvent<HTMLElement> | null, label: string, row?: string, from?: Element | null) => {
    const src = from ?? e?.currentTarget;
    if (src) flight.current = { from: src.getBoundingClientRect(), row, label };
  };

  const listen = () => {
    setVoice("listening");
    const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (still) {
      setTyped(SAID);
      setVoice("done");
      return;
    }
    for (let i = 1; i <= SAID.length; i++) timers.current.push(window.setTimeout(() => setTyped(SAID.slice(0, i)), 120 + i * 38));
    timers.current.push(
      window.setTimeout(() => {
        send(null, "Call Mum · 19:00", "Call Mum 19:00", voicePane.current);
        setVoice("done");
      }, 120 + SAID.length * 38 + 450),
    );
  };

  const reset = () => {
    timers.current.forEach(window.clearTimeout);
    timers.current = [];
    setQuiz(false);
    setVoice("idle");
    setTyped("");
    setRing("waiting");
    setRecall("question");
    setGraded(null);
  };

  const steps = [quiz, voice === "done", ring === "done", recall === "done"];
  const done = steps.filter(Boolean).length;
  const pct = (done / steps.length) * 100;
  const there = done === steps.length;

  // The app's Today, from what has happened so far, in time order.
  const rows = [
    quiz && { at: "09:00", title: "CN quiz", sub: "LT-1 · from the class group", fresh: true },
    { at: "11:00", title: "Physics lab", sub: "B-block" },
    ring !== "later" && { at: "18:00", title: "Integers", sub: ring === "done" ? "Learned · back on Sunday" : "20 minutes · your road", road: true },
    voice === "done" && { at: "19:00", title: "Call Mum", sub: "Said aloud", fresh: true },
    ring === "later" && { at: "19:30", title: "Integers", sub: "Moved from 18:00 · rings again", road: true },
  ].filter(Boolean) as { at: string; title: string; sub: string; fresh?: boolean; road?: boolean }[];

  return (
    <div className="relative mx-auto mt-6 max-w-[1080px]">
      {/* From where you are to where you're going: the headline, as a line you move along. */}
      <div className="mx-auto max-w-[760px]">
        <p className="text-center text-[0.72rem] font-medium uppercase tracking-[0.2em] text-muted-foreground">
          Try it · every tap moves you along
        </p>
        <div className="mt-4 grid grid-cols-[auto_1fr_auto] items-center gap-3 text-[13px]">
          <span className="text-muted-foreground">where you are</span>
          {/* A tube of glass, filling as you go, with a glass bead for you. */}
          <div className="liquid relative h-3.5 rounded-full p-[3px]">
            <div className="relative h-full">
              <div className="absolute inset-y-0 left-0 rounded-full bg-[linear-gradient(90deg,hsl(var(--primary)/0.85),hsl(var(--sun)/0.85))] transition-[width] duration-700 ease-out" style={{ width: `${pct}%` }} />
              <span
                ref={journey}
                className="absolute top-1/2 -translate-x-1/2 -translate-y-1/2 transition-[left] duration-700 [transition-timing-function:cubic-bezier(0.34,1.4,0.5,1)]"
                style={{ left: `${pct}%` }}
                aria-hidden="true"
              >
                <span className="block h-6 w-6 rounded-full border border-white/90 bg-[radial-gradient(circle_at_34%_28%,#fff_0_14%,hsl(228_90%_80%)_34%,hsl(var(--primary))_72%,hsl(240_55%_30%))] shadow-[inset_0_-2px_4px_rgb(0_0_0/0.18),0_6px_14px_-4px_hsl(var(--primary)/0.7)]" />
              </span>
            </div>
          </div>
          <span className={cn("inline-flex items-center gap-1.5 font-medium transition-colors", there ? "text-[hsl(256_55%_48%)]" : "text-indigo")}>
            <Flag className="h-3.5 w-3.5" aria-hidden="true" /> where you're going
          </span>
        </div>
        <p className="mt-2 min-h-5 text-center text-[13px] text-muted-foreground" aria-live="polite">
          {there
            ? "That's a day handled. CAT Quant, step 2 of 48: Factors and multiples is next."
            : `${done} of ${steps.length} done today`}
        </p>
      </div>

      <div className="mt-8 grid items-center gap-4 lg:grid-cols-[1fr_auto_1fr] lg:gap-8">
        <div className="grid gap-4">
          <Pane icon={MessageCircle} from="WhatsApp · CSE ’27" done={quiz}>
            <p className="text-[13.5px] leading-snug">
              “<mark className="rounded bg-[hsl(52_100%_62%/0.75)] px-0.5 text-ink">CN quiz</mark> shifted to{" "}
              <mark className="rounded bg-[hsl(205_80%_80%)] px-0.5 text-ink">Thursday 9 am</mark>,{" "}
              <mark className="rounded bg-[hsl(141_55%_78%)] px-0.5 text-ink">LT-1</mark>. Bring calculators.”
            </p>
            <div className="mt-3">
              {quiz ? (
                <Said text="In today's plan at 9:00, with a reminder." />
              ) : (
                <Act
                  onClick={(e) => {
                    send(e, "CN quiz · Thu 9:00", "CN quiz 09:00");
                    setQuiz(true);
                  }}
                >
                  Add to Thursday
                </Act>
              )}
            </div>
          </Pane>
          <div ref={voicePane}>
          <Pane icon={Mic} from="Say it" done={voice === "done"} delay={1}>
            {voice === "idle" ? (
              <div className="flex items-center gap-3">
                <button
                  type="button"
                  onClick={listen}
                  aria-label={`Say: ${SAID}`}
                  className="grid h-11 w-11 shrink-0 place-items-center rounded-full bg-primary text-white shadow-[0_8px_18px_-8px_hsl(var(--primary))] transition-transform active:scale-95"
                >
                  <Mic className="h-5 w-5" aria-hidden="true" />
                </button>
                <p className="text-[13px] leading-snug text-muted-foreground">Tap, and say: “{SAID}”</p>
              </div>
            ) : (
              <>
                <p className="text-[13.5px] leading-snug">
                  “{typed}
                  {voice === "listening" && <span className="ml-px inline-block h-3.5 w-px animate-pulse bg-primary align-middle" />}
                  {voice === "done" && "”"}
                </p>
                {voice === "done" && (
                  <div className="mt-2">
                    <Said text="A task at 19:00, from what you said." />
                  </div>
                )}
              </>
            )}
          </Pane>
          </div>
        </div>

        {/* The app's own Today, changing as you tap. */}
        <div className="mx-auto w-[250px] text-left sm:w-[270px]">
          <Phone>
            <div className="flex h-full flex-col bg-paper">
              <StatusBar time="17:58" />
              <div className="px-5 pt-4">
                <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Thursday</p>
                <p className="mt-1 font-serif text-[24px] leading-none tracking-tight">Today</p>
              </div>
              <ol ref={today} className="mt-4 space-y-1 px-3" aria-label="Today in the app">
                <AnimatePresence initial={false}>
                  {rows.map((r) => (
                    <m.li
                      key={r.title + r.at}
                      data-row={`${r.title} ${r.at}`}
                      layout="position"
                      initial={{ opacity: 0, x: 14 }}
                      animate={{ opacity: 1, x: 0 }}
                      exit={{ opacity: 0, x: -10 }}
                      // A row that a chip of glass is flying to appears as it lands.
                      transition={{ type: "spring", stiffness: 380, damping: 32, delay: r.fresh ? 0.55 : 0 }}
                      className={cn("flex items-start gap-2.5 rounded-xl px-2 py-1.5", (r.fresh || r.road) && "bg-white shadow-[0_6px_14px_-10px_rgb(0_0_0/0.5)]")}
                    >
                      <span className={cn("w-9 shrink-0 pt-px text-[11px] font-semibold tabular-nums", r.road ? "text-primary" : "text-ink-soft")}>{r.at}</span>
                      <span className="min-w-0 flex-1 border-l border-ink-line pl-2.5">
                        <span className="flex items-center gap-1.5 text-[12.5px] font-semibold leading-tight">
                          {r.title}
                          {r.road && ring === "done" && <Check className="h-3 w-3 text-[hsl(141_45%_34%)]" strokeWidth={3} aria-label="done" />}
                        </span>
                        <span className="block truncate text-[10.5px] text-ink-soft">{r.sub}</span>
                      </span>
                    </m.li>
                  ))}
                </AnimatePresence>
              </ol>
              <AnimatePresence>
                {ring === "waiting" && (
                  <m.div
                    initial={{ opacity: 0, y: -10 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -10 }}
                    className="mx-3 mt-auto mb-16 rounded-2xl bg-white/95 p-2.5 shadow-[0_8px_24px_-12px_rgb(0_0_0/0.35)]"
                  >
                    <p className="text-[9.5px] text-ink-soft">Saekhi · in 2 min</p>
                    <p className="text-[11.5px] font-semibold">Time for Integers</p>
                  </m.div>
                )}
              </AnimatePresence>
            </div>
            <AppNav active="today" />
          </Phone>
        </div>

        <div className="grid gap-4">
          <Pane icon={BellRing} from="Saekhi · 18:00" done={ring === "done"} delay={2}>
            <p className="text-[14px] font-semibold leading-snug">Time for Integers</p>
            <p className="text-[13px] leading-snug text-muted-foreground">About 20 minutes, then six cards.</p>
            <div className="mt-3 flex flex-wrap gap-2">
              {ring === "done" ? (
                <Said text="Learned. It comes back on Sunday, and Factors and multiples is next." />
              ) : (
                <>
                  <Act
                    onClick={(e) => {
                      send(e, "Integers · done ✓", "Integers 18:00");
                      setRing("done");
                    }}
                  >
                    Done
                  </Act>
                  {ring === "waiting" ? (
                    <Act
                      quiet
                      onClick={(e) => {
                        send(e, "Integers → 19:30", "Integers 19:30");
                        setRing("later");
                      }}
                    >
                      Later
                    </Act>
                  ) : (
                    <Said text="Moved to 19:30. It rings again then." />
                  )}
                </>
              )}
            </div>
          </Pane>
          <Pane icon={RefreshCcw} from="Brought back, before you'd forget" done={recall === "done"} delay={3}>
            <p className="font-serif text-[15px] leading-snug">What are the GCD and LCM of 12 and 18?</p>
            <div className="mt-3">
              {recall === "question" && (
                <Act quiet onClick={() => setRecall("answer")}>
                  Show answer
                </Act>
              )}
              {recall === "answer" && (
                <>
                  <p className="text-[13.5px] font-semibold">GCD 6, LCM 36.</p>
                  <div className="mt-2 flex gap-2">
                    <Act
                      quiet
                      onClick={(e) => {
                        send(e, "Again in a few minutes");
                        setGraded("again");
                        setRecall("done");
                      }}
                    >
                      Again
                    </Act>
                    <Act
                      onClick={(e) => {
                        send(e, "Kept ✓");
                        setGraded("good");
                        setRecall("done");
                      }}
                    >
                      Good
                    </Act>
                  </div>
                </>
              )}
              {recall === "done" && (
                <Said text={graded === "again" ? "Back in a few minutes, until it sticks." : "Kept. It comes back just before you'd forget it, a little later each time."} />
              )}
            </div>
          </Pane>
        </div>
      </div>

      <p className="mt-6 flex flex-wrap items-center justify-center gap-x-3 gap-y-1 text-center text-[12.5px] text-muted-foreground">
        <span>The app's own moments, drawn here. Nothing you tap on this page is kept.</span>
        {done > 0 && (
          <button type="button" onClick={reset} className="inline-flex items-center gap-1 font-medium text-indigo underline-offset-4 hover:underline">
            <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" /> Start again
          </button>
        )}
      </p>
    </div>
  );
}
