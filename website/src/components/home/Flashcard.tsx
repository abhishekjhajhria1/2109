import { useState } from "react";
import { AnimatePresence, m } from "framer-motion";

/*
 * A card from a road, to try: CAT Quant's real GCD and LCM card, word for
 * word (content/gmat-quant.json), shown and graded the way Review does it.
 * The grade says what happens next, which is what the memory model (FSRS-6,
 * ADR-0008) does with it.
 */
const CARD = {
  prompt: "What are the GCD and LCM of 12 and 18?",
  answer: "GCD 6, LCM 36.",
  hook: "GCD: biggest equal groups. LCM: when two cycles meet again.",
};

const GRADES = ["Again", "Hard", "Good", "Easy"];

export function Flashcard() {
  const [shown, setShown] = useState(false);
  const [graded, setGraded] = useState<string | null>(null);
  return (
    <div className="phone-screen rounded-[1.4rem] border border-ink/10 bg-paper p-5 font-app text-ink shadow-[0_24px_48px_-28px_rgb(20_24_60/0.45)]">
      <p className="flex items-center justify-between text-[11px] font-medium text-ink-soft">
        <span>CAT Quant · GCD and LCM</span>
        <span className="tabular-nums">01/06</span>
      </p>
      <p className="mt-4 font-serif text-[21px] leading-snug">{CARD.prompt}</p>
      <div aria-live="polite">
        <AnimatePresence mode="wait" initial={false}>
          {!shown ? (
            <m.button
              key="show"
              type="button"
              onClick={() => setShown(true)}
              exit={{ opacity: 0 }}
              className="mt-6 w-full rounded-full bg-primary px-4 py-3 text-sm font-semibold text-white transition-transform active:scale-[0.98]"
            >
              Show answer
            </m.button>
          ) : (
            <m.div key="answer" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
              <p className="mt-4 border-t border-ink/10 pt-4 text-lg font-semibold">{CARD.answer}</p>
              <p className="mt-1 text-[14px] text-primary">{CARD.hook}</p>
              {graded ? (
                <p className="mt-4 text-[13.5px] leading-snug text-ink-soft">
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
                      className="rounded-full border border-ink/15 bg-white py-2 text-[13px] font-semibold transition-colors hover:bg-ink/5"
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
