import { useEffect, useRef, useState, type ReactNode } from "react";
import {
  BellRing,
  BookOpen,
  Check,
  Inbox,
  LifeBuoy,
  MessageSquareText,
  Repeat,
  Route,
  Search,
  Sun,
  type LucideIcon,
} from "lucide-react";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { cn } from "@/lib/utils";

/*
 * How Saekhi works, in three steps (the owner, 30 Oct 2026: "... and then
 * understand our project easily", choosing "Yes, 3 steps"). Since 1 Nov 2026
 * in sarvam.ai's numbered panels: the open one wide, the others folded to
 * their number, moving on by themselves until the reader picks one. Each
 * carries a small drawing of the app doing it, in the app's own paper and
 * ink. Everything drawn works today; saying a goal in your own words is
 * Saekhi Horizon, and says so.
 */

function Mini({ children }: { children: ReactNode }) {
  return (
    <div aria-hidden="true" className="phone-screen w-full max-w-[320px] rounded-[1.4rem] border border-ink/10 bg-paper p-3.5 font-app text-ink shadow-[0_24px_48px_-28px_rgb(20_24_60/0.5)]">
      {children}
    </div>
  );
}

function Row({ at, title, sub, on }: { at: string; title: string; sub: string; on?: boolean }) {
  return (
    <div className={cn("flex items-start gap-2.5 rounded-xl px-2 py-1.5", on && "bg-white shadow-[0_6px_14px_-10px_rgb(0_0_0/0.5)]")}>
      <span className={cn("w-9 shrink-0 text-[11px] font-semibold tabular-nums", on ? "text-primary" : "text-ink-soft")}>{at}</span>
      <span className="min-w-0 border-l border-ink-line pl-2.5">
        <span className="block truncate text-[12px] font-semibold leading-tight">{title}</span>
        <span className="block truncate text-[10.5px] text-ink-soft">{sub}</span>
      </span>
    </div>
  );
}

const STEPS: { title: string; body: string; art: ReactNode }[] = [
  {
    title: "Tell it your goal",
    body: "An exam, a job, a skill: pick it from 83 roadmaps, and Saekhi lays the road, one step at a time.",
    art: (
      <Mini>
        <div className="flex items-center gap-2 rounded-xl bg-white px-2.5 py-1.5 text-[12px]">
          <Search className="h-3.5 w-3.5 text-ink-soft" />
          <span className="font-medium">CAT</span>
        </div>
        <div className="mt-2 flex items-center gap-2.5 rounded-xl bg-primary/10 px-2.5 py-2">
          <span className="grid h-5 w-5 shrink-0 place-items-center rounded-full bg-primary text-white">
            <Check className="h-3 w-3" strokeWidth={3} />
          </span>
          <span className="min-w-0 flex-1">
            <span className="block text-[12px] font-semibold leading-tight">CAT Quant</span>
            <span className="block truncate text-[10.5px] text-ink-soft">48 steps, in order</span>
          </span>
          <span className="text-[10.5px] font-semibold">Following</span>
        </div>
        <p className="mt-2.5 flex items-center gap-1.5 text-[10.5px] text-[hsl(32_100%_32%)]">
          <HorizonMark className="h-3 w-3" /> Soon, just say it: Saekhi Horizon
        </p>
      </Mini>
    ),
  },
  {
    title: "It plans every day around your life",
    body: "Classes, deadlines and the messages you keep go in. Today's step fits around all of it, at the hour you chose.",
    art: (
      <Mini>
        <p className="px-2 text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Today</p>
        <div className="mt-1 space-y-0.5">
          <Row at="09:00" title="CN quiz" sub="LT-1 · from WhatsApp" />
          <Row at="18:00" title="Integers" sub="20 minutes · your road" on />
          <Row at="19:00" title="Call Mum" sub="Said aloud" />
        </div>
      </Mini>
    ),
  },
  {
    title: "It keeps you going until you get there",
    body: "It teaches each step, reminds you at the right moment, brings back what you'd forget, and gets you back on track when the week falls apart.",
    art: (
      <Mini>
        <div className="flex items-start gap-2 rounded-xl bg-white p-2.5 shadow-[0_6px_14px_-10px_rgb(0_0_0/0.5)]">
          <BellRing className="mt-0.5 h-3.5 w-3.5 shrink-0 text-primary" />
          <span className="min-w-0">
            <span className="block text-[12px] font-semibold leading-tight">Time for Integers</span>
            <span className="block text-[10.5px] text-ink-soft">About 20 minutes, then six cards.</span>
          </span>
        </div>
        <div className="mt-2 flex items-center gap-2 px-1 text-[11px]">
          <span className="grid h-4 w-4 place-items-center rounded-full bg-[hsl(141_40%_38%)] text-white">
            <Check className="h-2.5 w-2.5" strokeWidth={3} />
          </span>
          <span className="font-semibold">Integers</span>
          <span className="text-ink-soft">learned · back on Sunday</span>
        </div>
        <div className="mt-1.5 flex items-center gap-2 px-1 text-[11px]">
          <span className="h-4 w-4 rounded-full border-2 border-primary" />
          <span className="font-semibold">Factors and multiples</span>
          <span className="text-primary">next</span>
        </div>
      </Mini>
    ),
  },
];

/** Every day, it... - the whole reach, each one working today. */
const DOES: { icon: LucideIcon; text: string }[] = [
  { icon: Inbox, text: "Catches anything, from any app, in one tap" },
  { icon: Sun, text: "Plans your day around your routine" },
  { icon: Route, text: "Lays the road to your exam, job or skill" },
  { icon: BookOpen, text: "Teaches each step, with an everyday example" },
  { icon: BellRing, text: "Reminds you at the moment it matters" },
  { icon: Repeat, text: "Brings back what you'd forget, just in time" },
  { icon: MessageSquareText, text: "Answers questions about what you kept" },
  { icon: LifeBuoy, text: "Gets you back on track when the week falls apart" },
];

export function HowSteps() {
  const [open, setOpen] = useState(0);
  const [picked, setPicked] = useState(false);
  const box = useRef<HTMLOListElement>(null);

  // The panels move on by themselves while they are in view, until the
  // reader picks one; with reduced motion they wait to be picked.
  useEffect(() => {
    const el = box.current;
    if (!el || picked || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    let t = 0;
    const io = new IntersectionObserver(([e]) => {
      window.clearInterval(t);
      if (e.isIntersecting) t = window.setInterval(() => setOpen((n) => (n + 1) % STEPS.length), 6000);
    }, { threshold: 0.5 });
    io.observe(el);
    return () => {
      io.disconnect();
      window.clearInterval(t);
    };
  }, [picked]);

  const pick = (i: number) => {
    setPicked(true);
    setOpen(i);
  };

  return (
    <section id="how" className="lazy-section section overflow-x-clip pt-8" aria-labelledby="how-title">
      <div className="container">
        <SectionHead
          eyebrow="How it works"
          title={
            <span id="how-title">
              Pick a goal. <span className="accent-word">Saekhi does the rest.</span>
            </span>
          }
        />

        <Reveal>
          <div className="relative isolate mt-14">
          <div aria-hidden="true" className="pool pool-sun -left-20 top-10 h-96 w-96" />
          <div aria-hidden="true" className="pool pool-dusk -right-16 -top-10 h-80 w-[26rem]" />
          <div aria-hidden="true" className="pool -bottom-16 left-1/3 h-72 w-[30rem]" />
          <ol ref={box} className="flex flex-col gap-3 lg:h-[34rem] lg:flex-row">
            {STEPS.map((s, i) => {
              const on = i === open;
              return (
                <li
                  key={s.title}
                  className={cn(
                    "frost group isolate overflow-hidden rounded-[1.6rem] transition-[flex-grow,background-color] duration-700 [transition-timing-function:cubic-bezier(0.22,1,0.36,1)] lg:min-w-[5.5rem]",
                    on ? "lg:flex-[6]" : "lg:flex-[1] lg:hover:bg-white/40",
                  )}
                >
                  <button
                    type="button"
                    onClick={() => pick(i)}
                    aria-expanded={on}
                    aria-controls={`step-${i}`}
                    className="absolute inset-0 z-10 hidden w-full cursor-pointer lg:block"
                    tabIndex={on ? -1 : 0}
                  >
                    <span className="sr-only">
                      Step {i + 1}: {s.title}
                    </span>
                  </button>
                  {/* Folded: the number at the top, the title running up the side. */}
                  <div
                    aria-hidden="true"
                    className={cn(
                      "absolute inset-0 hidden flex-col items-center justify-between py-7 transition-opacity duration-300 lg:flex",
                      on ? "pointer-events-none opacity-0" : "opacity-100 delay-200",
                    )}
                  >
                    <span className="text-sm tabular-nums text-muted-foreground">0{i + 1}</span>
                    <span className="whitespace-nowrap text-sm text-muted-foreground [writing-mode:vertical-rl] rotate-180">{s.title}</span>
                  </div>
                  {/* Open: everything, and the drawing at the foot. */}
                  <div
                    id={`step-${i}`}
                    className={cn(
                      "relative flex h-full flex-col p-7 transition-opacity duration-500 md:p-9 lg:w-[min(52rem,62vw)]",
                      on ? "opacity-100 delay-200" : "lg:pointer-events-none lg:opacity-0",
                    )}
                  >
                    <div
                      aria-hidden="true"
                      className="absolute inset-0 -z-10 bg-[radial-gradient(60%_70%_at_100%_100%,hsl(var(--sun-soft)/0.45),transparent_60%),radial-gradient(50%_60%_at_60%_120%,hsl(var(--dawn)/0.6),transparent_70%)]"
                    />
                    <span className="text-sm tabular-nums text-muted-foreground">0{i + 1}</span>
                    <div className="mt-4 grid flex-1 gap-8 md:grid-cols-[minmax(0,1fr)_minmax(0,1fr)] md:items-end">
                      <div className="self-start">
                        <h3 className="text-[1.9rem] leading-[1.1] md:text-[2.4rem]">{s.title}</h3>
                        <p className="mt-4 max-w-md text-[1.05rem] leading-relaxed text-muted-foreground">{s.body}</p>
                      </div>
                      <div className="flex justify-center [perspective:1000px] md:justify-end lg:origin-bottom-right lg:scale-[1.18]">
                        {/* The drawing floats, turned toward the words, and straightens when you reach for it. */}
                        <div className="w-full max-w-[320px] transition-transform duration-700 [transform:rotateY(-14deg)_rotateX(7deg)] [transition-timing-function:cubic-bezier(0.22,1,0.36,1)] group-hover:[transform:rotateY(-4deg)_rotateX(2deg)] max-lg:[transform:none]">
                          {s.art}
                        </div>
                      </div>
                    </div>
                  </div>
                </li>
              );
            })}
          </ol>
          </div>
        </Reveal>

        <Reveal className="mt-20 grid gap-8 lg:grid-cols-[18rem_1fr] lg:gap-16">
          <h3 className="text-[1.9rem] leading-tight">And every day, it…</h3>
          <ul className="grid gap-x-12 sm:grid-cols-2">
            {DOES.map(({ icon: I, text }) => (
              <li key={text} className="flex items-center gap-3.5 border-b py-4 text-[1.02rem] text-foreground/85">
                <I className="h-[18px] w-[18px] shrink-0 text-primary" aria-hidden="true" />
                {text}
              </li>
            ))}
          </ul>
        </Reveal>
      </div>
    </section>
  );
}
