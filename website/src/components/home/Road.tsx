import { useState } from "react";
import { AnimatePresence, m } from "framer-motion";
import { Phone, Shot } from "@/components/site/Phone";
import { Hand, Sticky, Tape } from "@/components/site/Notebook";
import { Reveal } from "@/components/site/Reveal";

/*
 * Your road (the notebook rebuild, 30 Oct 2026): a goal becomes a road, the
 * road is walked a step a day, each step is taught and then tested, and what
 * is learned is brought back before it fades. The three goals are real
 * roadmaps with their real sizes (content/); the phone is the app's own Path
 * screen; the card is CAT Quant's real GCD and LCM card, word for word
 * (content/gmat-quant.json); 1,906 steps carry a full lesson (counted 30 Oct).
 */

const GOALS = [
  { kind: "an exam", name: "CAT Quant", steps: 48, tilt: -3 },
  { kind: "a job", name: "Data analyst", steps: 34, tilt: 2 },
  { kind: "a skill", name: "Speaking to a room", steps: 7, tilt: -1.5 },
];

const CARD = {
  prompt: "What are the GCD and LCM of 12 and 18?",
  answer: "GCD 6, LCM 36.",
  hook: "GCD: biggest equal groups. LCM: when two cycles meet again.",
};

const GRADES = ["Again", "Hard", "Good", "Easy"];

/* How much you'd still remember, drawn in pencil: studied once, it slides
   away; brought back on days 1, 4 and 11, it stays. The shape of spaced
   recall, not a measurement of anyone. */
const ONCE = "M10 14 C 30 52, 60 76, 120 86 C 170 92, 230 94, 290 95";
const KEPT = "M10 14 C 16 26, 20 30, 26 32 L 28 14 C 40 30, 56 38, 70 40 L 72 14 C 100 26, 130 32, 150 34 L 152 14 C 200 20, 250 24, 290 26";

function Flashcard() {
  const [shown, setShown] = useState(false);
  const [graded, setGraded] = useState<string | null>(null);
  return (
    <div className="relative rounded-sm border border-ink/10 bg-white p-6 pt-8 font-app text-ink shadow-card">
      <span aria-hidden="true" className="absolute inset-x-0 top-4 h-px bg-[hsl(var(--margin)/0.7)]" />
      <p className="font-hand text-lg text-redpen">test yourself</p>
      <p className="mt-1 font-serif text-[22px] leading-snug">{CARD.prompt}</p>
      <div aria-live="polite">
        <AnimatePresence mode="wait" initial={false}>
          {!shown ? (
            <m.button
              key="show"
              type="button"
              onClick={() => setShown(true)}
              exit={{ opacity: 0 }}
              className="mt-5 w-full rounded-md border-2 border-ink bg-primary px-4 py-2.5 text-sm font-semibold text-white shadow-[3px_3px_0_0_hsl(213_13%_14%)] active:shadow-none"
            >
              Show answer
            </m.button>
          ) : (
            <m.div key="answer" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
              <p className="mt-4 border-t border-dashed border-ink/20 pt-4 text-lg font-semibold">{CARD.answer}</p>
              <p className="mt-1 font-hand text-[17px] text-primary">{CARD.hook}</p>
              {graded ? (
                <p className="mt-4 text-[14px] leading-snug text-ink-soft">
                  {graded === "Again"
                    ? "It comes back in a few minutes, until it sticks."
                    : "Kept. It comes back just before you'd forget it, a little further apart each time."}{" "}
                  <button
                    type="button"
                    onClick={() => {
                      setShown(false);
                      setGraded(null);
                    }}
                    className="font-semibold text-primary underline underline-offset-2"
                  >
                    Try it again
                  </button>
                </p>
              ) : (
                <div className="mt-4 grid grid-cols-4 gap-1.5" role="group" aria-label="How well did you know it?">
                  {GRADES.map((g) => (
                    <button
                      key={g}
                      type="button"
                      onClick={() => setGraded(g)}
                      className="rounded-md border border-ink/15 py-2 text-[13px] font-semibold transition-colors hover:bg-ink/5"
                    >
                      {g}
                    </button>
                  ))}
                </div>
              )}
            </m.div>
          )}
        </AnimatePresence>
      </div>
    </div>
  );
}

export function Road() {
  return (
    <section id="road" className="lazy-section section overflow-x-clip" aria-labelledby="road-title">
      <div className="container">
        <Reveal className="max-w-2xl">
          <p className="eyebrow">your road</p>
          <h2 id="road-title" className="h-section mt-3">
            From where you are to <span className="accent-word">where you're going.</span>
          </h2>
          <p className="lede mt-5">
            83 roadmaps for exams, jobs and skills. Saekhi puts the steps in the order each one builds on the last, teaches
            each one, and keeps it learned.
          </p>
        </Reveal>

        <ul className="mt-12 flex flex-wrap gap-5">
          {GOALS.map((g, i) => (
            <Reveal as="li" key={g.name} delay={i * 90}>
              <Sticky tilt={g.tilt} className="w-[200px]">
                <p className="font-hand text-base text-ink/70">{g.kind}</p>
                <p className="font-hand text-2xl font-bold leading-tight">{g.name}</p>
                <p className="mt-1 font-hand text-base text-ink/70">{g.steps} steps, in order</p>
              </Sticky>
            </Reveal>
          ))}
        </ul>

        <div className="mt-16 grid items-start gap-14 lg:grid-cols-[auto_minmax(0,1fr)] lg:gap-20">
          <Reveal className="relative mx-auto w-[270px] sm:w-[290px]">
            <Tape className="-top-3 left-6 -rotate-6" />
            <Tape className="-top-3 right-6 rotate-6" />
            <Phone>
              <Shot name="path" alt="Saekhi's Path toward GMAT Focus: 1 of 41 held, 15 ready now, a numbered road from Integers and Factors and multiples onwards, each saying how many it opens." />
            </Phone>
            <Hand tone="blue" className="mt-5 block text-center text-lg">
              the real Path screen: your road, in order
            </Hand>
          </Reveal>

          <div className="space-y-12">
            <Reveal className="max-w-md">
              <Hand tone="red" className="text-2xl">
                every step comes with a lesson
              </Hand>
              <p className="mt-2 leading-relaxed text-muted-foreground">
                Over 1,900 steps are explained in plain words, with an everyday example and one line to remember. Then
                Saekhi tests you, like this:
              </p>
              <div className="mt-5 -rotate-1">
                <Flashcard />
              </div>
              <Hand tone="pencil" className="mt-3 block text-base">
                the real card, from CAT Quant's road
              </Hand>
            </Reveal>

            <Reveal className="max-w-md">
              <Hand tone="red" className="text-2xl">
                …and keeps it learned
              </Hand>
              <p className="mt-2 leading-relaxed text-muted-foreground">
                Studied once, most of a topic is gone within a week. Saekhi brings each one back just before you'd forget
                it, a little further apart each time.
              </p>
              <svg viewBox="0 0 300 110" className="mt-4 w-full max-w-sm" role="img" aria-label="A sketch: studied once, memory slides away within a week; brought back on days 1, 4 and 11, it stays high.">
                <path d="M10 6 V100 H296" fill="none" stroke="hsl(var(--pencil) / 0.6)" strokeWidth={1.5} />
                <path d={ONCE} fill="none" stroke="hsl(var(--pencil))" strokeWidth={2} strokeDasharray="4 5" />
                <path d={KEPT} fill="none" stroke="hsl(var(--primary-bright))" strokeWidth={3} strokeLinecap="round" strokeLinejoin="round" />
                <text x="196" y="86" className="fill-pencil font-hand text-[15px]">studied once</text>
                <text x="176" y="52" className="fill-primary-bright font-hand text-[15px]">brought back</text>
              </svg>
            </Reveal>
          </div>
        </div>
      </div>
    </section>
  );
}
