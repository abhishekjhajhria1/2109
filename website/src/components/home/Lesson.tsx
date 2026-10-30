import { useState } from "react";
import { AnimatePresence, m } from "framer-motion";
import { BookOpen, Image, Lightbulb, Repeat, Sparkles, Sun } from "lucide-react";
import { Status } from "@/components/ui/badge";
import { Phone, StatusBar } from "@/components/site/Phone";
import { Reveal } from "@/components/site/Reveal";

/*
 * It teaches, too (the owner, 30 Oct 2026: "help user through unorganised
 * life by planning and teaching user through it"). The lesson is the real one
 * on CAT Quant's road (content/gmat-quant.json, quant/arithmetic/gcd-lcm),
 * laid out as the concept sheet lays it out (app/lib/sheets/concept.dart: the
 * explanation, "In daily life", the diagram, "Remember it"), and the card is
 * that concept's first card, word for word. 1,906 concepts carry an
 * explanation, an example and a hook (counted 30 Oct 2026).
 */

const LESSON = {
  title: "GCD and LCM",
  // The lesson's first sentence: the rest of the explanation is further down
  // the sheet, as it is in the app, so the phone has room for the whole shape.
  explanation:
    "The greatest common divisor is the largest number dividing both; the lowest common multiple is the smallest number both divide into.",
  example:
    "Two buses leave the depot together, one every 12 minutes and one every 18: they next leave together after the LCM, 36 minutes.",
  caption: "12 = 2² × 3 and 18 = 2 × 3²",
  columns: ["", "GCD", "LCM"],
  rows: [
    ["Take each prime's", "Lower power", "Higher power"],
    ["Result", "2 × 3 = 6", "2² × 3² = 36"],
    ["Answers", "Largest equal groups", "When cycles line up"],
  ],
  hook: "GCD: biggest equal groups. LCM: when two cycles meet again.",
  prompt: "What are the GCD and LCM of 12 and 18?",
  answer: "GCD 6, LCM 36.",
};

const PARTS = [
  { icon: BookOpen, title: "In plain words", body: "What it is, in a few sentences, without the textbook." },
  { icon: Sun, title: "In daily life", body: "Where you'd actually meet it: buses, gift packs, a shirt on sale." },
  { icon: Image, title: "As a picture", body: "A small diagram, when one says it faster." },
  { icon: Lightbulb, title: "One line to remember", body: "The hook you'll still have in the exam hall." },
  { icon: Repeat, title: "Then it tests you", body: "A few cards, brought back just before you'd forget them." },
];

const GRADES = ["Again", "Hard", "Good", "Easy"];

function Sheet() {
  return (
    <div className="flex h-full flex-col bg-paper">
      <StatusBar />
      <div className="mx-auto mt-3 h-1 w-9 rounded-full bg-ink/15" />
      <div className="px-5 pt-3">
        <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">CAT Quant · step 5</p>
        <p className="mt-1 font-serif text-[24px] leading-none tracking-tight">{LESSON.title}</p>
        <p className="mt-3 text-[11.5px] leading-[1.45] text-ink/85">{LESSON.explanation}</p>
      </div>
      <div className="mx-5 mt-3 border-l-2 border-primary/50 pl-3">
        <p className="text-[9.5px] font-semibold uppercase tracking-[0.14em] text-ink-soft">In daily life</p>
        <p className="mt-1 text-[11.5px] leading-[1.45]">{LESSON.example}</p>
      </div>
      <figure className="mx-4 mt-3 rounded-xl bg-white p-2.5 shadow-[0_6px_16px_-12px_rgb(0_0_0/0.45)]">
        <table className="w-full text-left text-[10px] leading-tight">
          <thead>
            <tr>
              {LESSON.columns.map((c) => (
                <th key={c} scope="col" className="pb-1.5 font-semibold text-ink-soft">
                  {c}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {LESSON.rows.map((r) => (
              <tr key={r[0]} className="border-t border-ink/10">
                <th scope="row" className="py-1.5 pr-1.5 align-top font-normal text-ink-soft">
                  {r[0]}
                </th>
                {r.slice(1).map((c) => (
                  <td key={c} className="py-1.5 pr-1.5 align-top font-semibold">
                    {c}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
        <figcaption className="mt-1.5 text-[9.5px] text-ink-soft">{LESSON.caption}</figcaption>
      </figure>
      <div className="mx-4 mt-3 rounded-xl bg-ink px-3 py-2.5 text-white">
        <p className="text-[9.5px] font-semibold uppercase tracking-[0.14em] text-white/60">Remember it</p>
        <p className="mt-1 font-serif text-[13.5px] leading-snug">{LESSON.hook}</p>
      </div>
    </div>
  );
}

export function LessonBlock() {
  const [shown, setShown] = useState(false);
  const [graded, setGraded] = useState<string | null>(null);

  return (
    <div className="mt-24 grid items-center gap-12 lg:mt-32 lg:grid-cols-[minmax(0,1fr)_auto] lg:gap-20">
      <div>
        <Reveal>
          <p className="eyebrow">It teaches, too</p>
          <h3 className="mt-4 max-w-xl font-display text-3xl font-bold leading-tight md:text-5xl">
            Each step explained, the way a good teacher would.
          </h3>
          <p className="lede mt-5 max-w-xl">
            A road is only useful if you can walk it. So over 1,900 steps come with a short lesson, and every lesson ends
            the same way: Saekhi tests you, then keeps it learned.
          </p>
        </Reveal>
        <ul className="mt-8 grid gap-3 sm:grid-cols-2">
          {PARTS.map((p, i) => (
            <Reveal as="li" key={p.title} delay={(i % 2) * 70} className="flex gap-3 rounded-2xl border bg-surface/60 p-4">
              <p.icon className="mt-0.5 h-4 w-4 shrink-0 text-primary-bright" aria-hidden="true" />
              <span>
                <span className="block text-sm font-semibold">{p.title}</span>
                <span className="mt-0.5 block text-sm leading-relaxed text-muted-foreground">{p.body}</span>
              </span>
            </Reveal>
          ))}
          <Reveal as="li" delay={70} className="flex gap-3 rounded-2xl border border-coming/50 bg-coming/5 p-4">
            <Sparkles className="mt-0.5 h-4 w-4 shrink-0 text-coming" aria-hidden="true" />
            <span>
              <span className="flex items-center gap-2 text-sm font-semibold">
                Explained again, your way <Status state="building" />
              </span>
              <span className="mt-0.5 block text-sm leading-relaxed text-muted-foreground">
                Still stuck? Saekhi Horizon, our cloud AI, explains it another way, at your level. With your own key, you can ask today.
              </span>
            </span>
          </Reveal>
        </ul>
      </div>

      <div className="mx-auto flex w-full max-w-[640px] flex-col items-center gap-6 sm:flex-row sm:items-end sm:justify-center lg:w-auto">
        <Reveal className="w-[270px] shrink-0 sm:w-[290px]">
          <Phone>
            <Sheet />
          </Phone>
        </Reveal>

        <Reveal delay={140} className="w-full max-w-[300px] sm:mb-10 sm:w-[260px]">
          <div className="rounded-3xl bg-paper p-5 font-app text-ink shadow-card">
            <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Test yourself</p>
            <p className="mt-2 font-serif text-[19px] leading-snug">{LESSON.prompt}</p>
            <div aria-live="polite">
              <AnimatePresence mode="wait" initial={false}>
                {!shown ? (
                  <m.button
                    key="show"
                    type="button"
                    onClick={() => setShown(true)}
                    exit={{ opacity: 0 }}
                    className="mt-5 w-full rounded-full bg-primary px-4 py-2.5 text-sm font-semibold text-white transition-transform duration-150 active:scale-[0.98]"
                  >
                    Show answer
                  </m.button>
                ) : (
                  <m.div key="answer" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
                    <p className="mt-4 border-t border-ink/10 pt-4 text-[15px] font-semibold">{LESSON.answer}</p>
                    {graded ? (
                      <p className="mt-4 text-[13px] leading-snug text-ink-soft">
                        {graded === "Again"
                          ? "It comes back in a few minutes, until it sticks."
                          : "Kept. It comes back just before you'd forget it, a little further apart each time."}{" "}
                        <button
                          type="button"
                          onClick={() => {
                            setShown(false);
                            setGraded(null);
                          }}
                          className="font-semibold text-primary underline-offset-2 hover:underline"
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
                            className="rounded-xl bg-ink/[0.06] py-2 text-[12px] font-semibold transition-colors hover:bg-ink/10"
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
          <p className="mt-3 text-center text-xs text-muted-foreground sm:text-left">The real lesson and card, from CAT Quant's road.</p>
        </Reveal>
      </div>
    </div>
  );
}
