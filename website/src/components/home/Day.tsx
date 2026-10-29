import { useRef, useState } from "react";
import { m as motion, useMotionValueEvent, useScroll, useSpring, useTransform } from "framer-motion";
import { Walker } from "@/components/site/Scenes";
import { Status } from "@/components/ui/badge";
import { Mark } from "@/components/site/Logo";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { DAY } from "@/content/home";
import { cn } from "@/lib/utils";

/** One messy day, with a line that fills as the day goes by. */
export function Day() {
  const track = useRef<HTMLOListElement>(null);
  const { scrollYProgress } = useScroll({ target: track, offset: ["start 75%", "end 55%"] });
  const fill = useSpring(scrollYProgress, { stiffness: 120, damping: 30, restDelta: 0.001 });
  // The student walks down the day with the reader, and stops when they stop.
  const top = useTransform(fill, (v) => `${v * 100}%`);
  const [walking, setWalking] = useState(false);
  const still = useRef<number>(0);
  useMotionValueEvent(scrollYProgress, "change", () => {
    setWalking(true);
    window.clearTimeout(still.current);
    still.current = window.setTimeout(() => setWalking(false), 180);
  });

  return (
    <section id="day" className="section" aria-labelledby="day-title">
      <div className="container">
        <SectionHead
          center
          eyebrow="How it helps"
          title={<span id="day-title">One messy day, with Saekhi.</span>}
          lede="Thursday. A quiz, a lab record, a shortlist, and an interview that moves."
        />

        <div className="relative mx-auto mt-16 max-w-4xl">
          <div aria-hidden="true" className="absolute bottom-0 left-[1.2rem] top-0 w-px bg-border md:left-1/2">
            <motion.div style={{ scaleY: fill }} className="h-full w-full origin-top bg-gradient-to-b from-primary-bright via-primary to-chaos-coral" />
            <motion.div style={{ top }} className="absolute left-1/2 z-10 w-11 -translate-x-1/2 -translate-y-full md:w-14">
              <Walker walking={walking} />
            </motion.div>
          </div>
          <ol ref={track}>

          {DAY.map((m, i) => {
            const right = i % 2 === 1;
            return (
              <li key={m.time} className={cn("relative grid pb-10 pl-12 last:pb-0 md:grid-cols-2 md:pl-0", i > 0 && "md:-mt-20")}>
                <span
                  aria-hidden="true"
                  className="absolute left-[1.2rem] top-5 h-3 w-3 -translate-x-1/2 rounded-full border-2 border-primary-bright bg-background md:left-1/2"
                />
                <Reveal
                  className={cn(
                    "md:w-[calc(100%-3rem)]",
                    right ? "md:col-start-2 md:ml-12" : "md:col-start-1 md:ml-auto md:mr-12",
                  )}
                >
                  <div className="card p-5">
                    <div className="flex items-center justify-between gap-3">
                      <p className="flex items-center gap-2 text-xs text-muted-foreground">
                        <span className="grid h-5 w-5 place-items-center rounded-md bg-paper text-ink">
                          <Mark className="h-4 w-4" />
                        </span>
                        Saekhi &middot; <time className="font-semibold tabular-nums text-foreground">{m.time}</time>
                      </p>
                      <Status coming={m.coming} />
                    </div>
                    <p className="mt-3 text-lg font-medium leading-snug">
                      {m.quote ? <>&ldquo;{m.said}&rdquo;</> : m.said}
                    </p>
                    <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{m.note}</p>
                  </div>
                </Reveal>
              </li>
            );
          })}
          </ol>
        </div>
      </div>
    </section>
  );
}
