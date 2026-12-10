import { useState } from "react";
import { AnimatePresence, m, useReducedMotion } from "framer-motion";
import { ChevronRight } from "lucide-react";
import { Choice } from "@/components/site/Choice";
import { Plate } from "@/components/site/Plate";
import { Notice } from "@/components/site/Screens";
import { Ref, SectionHead } from "@/components/site/Section";

/*
 * Goals left behind, and getting back to them (the owner, 30 Oct 2026: "complete
 * the goals that are left behind ... how we make user do whatever they want to
 * do"). The sheet is the routine's record as Settings shows it (ADR-0035,
 * sheets/settings.dart _Kept), word for word; the three voices are the core's
 * own lines (crates/core/src/butler.rs). A day never managed is not shouted
 * at in a colour: as in the app, it is only quieter.
 *
 * Since 10 Dec 2026 in Plates (dec-site-plates): the record is a sheet hung
 * on butter (keeping up's fill on the home page), the ways are the home
 * page's questions and answers (.qa), the voices a Choice, and each
 * notification a sheet with a hairline.
 */

const WAYS = [
  { title: "A mirror, not a scoreboard", body: "No streak, no score, no bar to fill. Just what your promise came to, day by day." },
  { title: "Nothing resets", body: "There is no chain to break. A bad week costs you nothing you built." },
  { title: "Today never counts as missed", body: "Today isn't over. Saekhi never tells you at 9 am that you failed at something you have all day to do." },
  { title: "What didn't happen moves on", body: "The evening look-back carries it to tomorrow, so nothing is dropped and nothing piles up." },
  { title: "Away for a week? Nothing is lost", body: "Everything you kept and learned is still there when you come back." },
];

const VOICES = [
  {
    value: "plain",
    label: "Plain",
    nudge: "Closest to gone. A few minutes now keeps it.",
    evening: "Nothing was done today. It moves to tomorrow.",
  },
  {
    value: "warm",
    label: "Warm",
    nudge: "This one is slipping. A few minutes now, and it stays.",
    evening: "Today got away from you. It happens - tomorrow has room.",
  },
  {
    value: "roast",
    label: "Roast",
    nudge: "About to forget this. Five minutes, then back to your scrolling.",
    evening: "Today was a write-off. Tomorrow isn't yet.",
  },
] as const;

const WEEK: [string, string][] = [
  ["Monday", "4/4"],
  ["Tuesday", "3/4"],
  ["Wednesday", "0/4"],
  ["Thursday", "2/3"],
];

/** The routine's record, as the app's Settings draws it: the figure, each day's count, and the one offer of help. */
function Kept() {
  return (
    <div className="card p-5 sm:p-6">
      <div className="text-[13px] font-medium text-muted-foreground">Your routine</div>
      <div className="mt-1 font-display text-[24px] leading-none">Mon to Thu, evening</div>
      <div className="mt-6 font-display text-[52px] leading-none tabular-nums">9 of 15</div>
      <div className="mt-1.5 text-[13px] text-muted-foreground">kept, over the last four weeks</div>
      <ul className="mt-3 flex flex-wrap gap-x-3.5 gap-y-1">
        {WEEK.map(([d, k]) => (
          <li key={d} className={`text-[13px] tabular-nums ${k.startsWith("0/") ? "text-faint" : "text-muted-foreground"}`}>
            {d} {k}
          </li>
        ))}
      </ul>
      <div className="mt-5 flex items-center gap-3 rounded-[14px] bg-surface-2 px-3.5 py-3">
        <span className="min-w-0 flex-1">
          <span className="block text-[14.5px] font-medium">Drop Wednesday</span>
          <span className="block text-[12.5px] text-muted-foreground">Never once managed, in four weeks</span>
        </span>
        <ChevronRight className="h-4 w-4 text-muted-foreground" aria-hidden="true" />
      </div>
    </div>
  );
}

export function BackOnTrack() {
  const [voice, setVoice] = useState<(typeof VOICES)[number]["value"]>(VOICES[0].value);
  const v = VOICES.find((x) => x.value === voice) ?? VOICES[0];
  // Under reduced motion the voices only cross-fade; nothing rises.
  const dy = useReducedMotion() ? 0 : 1;

  return (
    <section id="back" className="lazy-section after" aria-labelledby="back-title">
      <div className="container">
        <SectionHead
          id="back-title"
          title="Fell behind? Saekhi gets you back, without the guilt."
          lede="Most apps punish a missed day. Saekhi shows you what your promise came to, asks whether the promise was wrong, and helps you make one you'll keep."
        />

        <div className="mt-[clamp(40px,6vw,72px)] grid items-center gap-12 lg:grid-cols-[minmax(0,5fr)_minmax(0,6fr)] lg:gap-[clamp(48px,6vw,96px)]">
          <Plate on="butter" className="drawn" drawn={<Kept />} />
          <div>
            <h3 className="text-[clamp(28px,3vw,38px)]">You said when. It holds you to it.</h3>
            <p className="mt-5 text-[clamp(20px,1.8vw,24px)] font-medium leading-snug">“9 of 15, and never once on a Wednesday.”</p>
            <p className="mt-4 max-w-[36rem] text-muted-foreground">
              Deciding when and where you'll do something makes doing it far more likely
              <Ref n={8} />. So your routine is a promise, and Saekhi shows you, kindly and exactly, where it holds and where it
              doesn't, then offers to make it smaller.
            </p>
          </div>
        </div>

        <dl className="qa">
          {WAYS.map((w) => (
            <div key={w.title}>
              <dt>{w.title}</dt>
              <dd>{w.body}</dd>
            </div>
          ))}
        </dl>

        <div className="mt-[clamp(56px,8vw,96px)] grid items-center gap-10 border-t pt-[clamp(40px,6vw,72px)] lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)] lg:gap-[clamp(48px,6vw,96px)]">
          <div>
            <h3 className="text-[clamp(28px,3.2vw,44px)] leading-[1.02]">Plain by default. Tough love, if you ask for it.</h3>
            <p className="mt-5 max-w-[34rem] text-muted-foreground">
              Pick how Saekhi talks to you, in a calm moment, and change it whenever you like. Roast is never switched on for
              you: it is a deal you make with yourself.
            </p>
            <Choice label="How Saekhi speaks" options={VOICES} value={voice} onChange={setVoice} className="mt-7" />
          </div>
          <div className="w-full max-w-[420px] lg:justify-self-end">
            <div aria-live="polite">
              <AnimatePresence mode="wait" initial={false}>
                <m.div
                  key={v.value}
                  initial={{ opacity: 0, y: 10 * dy }}
                  animate={{ opacity: 1, y: 0 }}
                  exit={{ opacity: 0, y: -8 * dy }}
                  transition={{ duration: 0.25, ease: [0.22, 1, 0.36, 1] }}
                  className="space-y-2.5"
                >
                  <Notice title="Bayes' rule" body={v.nudge} time="16:10" />
                  <Notice title="This evening" body={v.evening} time="22:30" />
                </m.div>
              </AnimatePresence>
            </div>
            <p className="mt-4 text-[13px] text-faint">Real lines Saekhi writes, in each voice.</p>
          </div>
        </div>
      </div>
    </section>
  );
}
