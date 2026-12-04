import { useState } from "react";
import { AnimatePresence, m } from "framer-motion";
import { ChevronRight } from "lucide-react";
import { Phone, StatusBar } from "@/components/site/Phone";
import { Notice } from "@/components/site/Screens";
import { Reveal } from "@/components/site/Reveal";
import { Ref, SectionHead } from "@/components/site/Section";
import { cn } from "@/lib/utils";

/*
 * Goals left behind, and getting back to them (the owner, 30 Oct 2026: "complete
 * the goals that are left behind ... how we make user do whatever they want to
 * do"). The phone is the routine's record as Settings shows it (ADR-0035,
 * sheets/settings.dart _Kept), word for word; the three voices are the core's
 * own lines (crates/core/src/butler.rs). A day never managed is not shouted
 * at in a colour: as in the app, it is only quieter.
 *
 * Since 4 Dec 2026 the words around the phone are the film's page (film.css):
 * the promise as a line of Newsreader under a hairline, the ways as the home
 * page's promises, and the voices as a 2px frame with the chosen one in
 * ivory. The notifications are the app's own, on the black page.
 */

const WAYS = [
  { title: "A mirror, not a scoreboard", body: "No streak, no score, no bar to fill. Just what your promise came to, day by day." },
  { title: "Nothing resets", body: "There is no chain to break. A bad week costs you nothing you built." },
  { title: "Today never counts as missed", body: "Today isn't over. Saekhi never tells you at 9 am that you failed at something you have all day to do." },
  { title: "What didn't happen moves on", body: "The evening look-back carries it to tomorrow, so nothing is dropped and nothing piles up." },
  { title: "Away for a week? Nothing is lost", body: "Everything you kept and learned is still there when you come back." },
];

/** A smaller headline, as the home page's promises set theirs (film.css .promises b): Newsreader 400 at its text size. */
const HEAD = "font-display font-normal tracking-normal [font-variation-settings:'opsz'_24]";
/** A label inside a section: the film's small capitals, in ivory - the section's own label is the one in gold. */
const SUB_KICK = "text-[11.5px] font-medium uppercase leading-[1.2] tracking-[0.24em] text-muted-foreground";

const VOICES = [
  {
    id: "plain",
    label: "Plain",
    nudge: "Closest to gone. A few minutes now keeps it.",
    evening: "Nothing was done today. It moves to tomorrow.",
  },
  {
    id: "warm",
    label: "Warm",
    nudge: "This one is slipping. A few minutes now, and it stays.",
    evening: "Today got away from you. It happens - tomorrow has room.",
  },
  {
    id: "roast",
    label: "Roast",
    nudge: "About to forget this. Five minutes, then back to your scrolling.",
    evening: "Today was a write-off. Tomorrow isn't yet.",
  },
];

const WEEK: [string, string][] = [
  ["Monday", "4/4"],
  ["Tuesday", "3/4"],
  ["Wednesday", "0/4"],
  ["Thursday", "2/3"],
];

function Kept() {
  return (
    <div className="flex h-full flex-col bg-paper">
      <StatusBar />
      <div className="px-5 pt-6">
        <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Your routine</p>
        <p className="mt-1 font-serif text-[24px] leading-none tracking-tight">Mon to Thu, 6 pm</p>
      </div>
      <div className="mt-6 px-5">
        <p className="font-serif text-[44px] leading-none tracking-tight tabular-nums">9 of 15</p>
        <p className="mt-1 text-[12px] text-ink-soft">kept, over the last four weeks</p>
      </div>
      <ul className="mt-4 flex flex-wrap gap-x-3.5 gap-y-1.5 px-5">
        {WEEK.map(([d, k]) => (
          <li key={d} className={cn("text-[11.5px] tabular-nums", k.startsWith("0/") ? "text-faint" : "text-muted-foreground")}>
            {d} {k}
          </li>
        ))}
      </ul>
      <div className="mx-4 mt-5 flex items-center gap-3 rounded-xl bg-white px-3 py-3 shadow-[0_6px_18px_-12px_rgb(0_0_0/0.4)]">
        <span className="min-w-0 flex-1">
          <span className="block text-[13px] font-semibold">Drop Wednesday</span>
          <span className="block text-[11px] text-ink-soft">Never once managed, in four weeks</span>
        </span>
        <ChevronRight className="h-4 w-4 text-ink-soft" aria-hidden="true" />
      </div>
      <p className="mt-auto px-5 pb-6 text-[11px] leading-snug text-ink-soft">
        No bar, no ring, no percentage: a promise made smaller is a promise made true.
      </p>
    </div>
  );
}

export function BackOnTrack() {
  const [voice, setVoice] = useState(VOICES[0].id);
  const v = VOICES.find((x) => x.id === voice) ?? VOICES[0];

  return (
    <section id="back" className="lazy-section relative border-t py-[clamp(84px,14vh,160px)]" aria-labelledby="back-title">
      <div className="container">
        <SectionHead
          eyebrow="Back on track"
          title={
            <span id="back-title">
              Fell behind? Saekhi gets you back, <em className="text-gold-hot">without the guilt.</em>
            </span>
          }
          lede="Most apps punish a missed day. Saekhi shows you what your promise came to, asks whether the promise was wrong, and helps you make one you'll keep."
        />

        <div className="mt-[clamp(48px,7vw,88px)] grid items-start gap-14 lg:grid-cols-[auto_minmax(0,1fr)] lg:gap-24">
          <Reveal className="mx-auto w-[270px] sm:w-[290px]">
            <Phone>
              <Kept />
            </Phone>
          </Reveal>
          <div>
            <Reveal className="border-t pt-6">
              <p className={SUB_KICK}>You said when. It holds you to it.</p>
              <p className="mt-5 font-display text-[clamp(28px,3vw,42px)] leading-[1.1]">
                “9 of 15, and never once on a Wednesday.”
              </p>
              <p className="mt-5 max-w-[36rem] leading-relaxed text-muted-foreground">
                Deciding when and where you'll do something makes doing it far more likely
                <Ref n={8} />. So your routine is a promise, and Saekhi shows you, kindly and exactly, where it holds and where it
                doesn't, then offers to make it smaller.
              </p>
            </Reveal>
            <ul className="mt-[clamp(40px,5vw,64px)] grid gap-x-[clamp(28px,4vw,56px)] sm:grid-cols-2">
              {WAYS.map((w, i) => (
                <Reveal as="li" key={w.title} delay={(i % 2) * 70} className="border-t pb-7 pt-[22px]">
                  <span className={`${HEAD} block text-[21px] leading-[1.2]`}>{w.title}</span>
                  <span className="mt-2 block text-[15px] leading-relaxed text-muted-foreground">{w.body}</span>
                </Reveal>
              ))}
            </ul>
          </div>
        </div>

        <Reveal className="mt-[clamp(72px,10vw,128px)] border-t pt-[clamp(40px,6vw,72px)]">
          <div className="grid items-center gap-12 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)] lg:gap-24">
            <div>
              <p className={SUB_KICK}>Your voice</p>
              <h3 className="mt-5 text-[clamp(28px,3.2vw,44px)] leading-[1.06]">Plain by default. Tough love, if you ask for it.</h3>
              <p className="mt-5 max-w-[34rem] leading-relaxed text-muted-foreground">
                Pick how Saekhi talks to you, in a calm moment, and change it whenever you like. Roast is never switched on for
                you: it is a deal you make with yourself.
              </p>
              <div role="tablist" aria-label="How Saekhi speaks" className="mt-7 inline-flex rounded-[2px] p-[3px] shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.13)]">
                {VOICES.map((x) => (
                  <button
                    key={x.id}
                    type="button"
                    role="tab"
                    aria-selected={x.id === voice}
                    aria-controls="back-voice"
                    onClick={() => setVoice(x.id)}
                    className={cn(
                      "min-h-[40px] rounded-[1px] px-4 text-sm font-medium transition-colors duration-200",
                      x.id === voice ? "bg-foreground text-background" : "text-muted-foreground hover:text-foreground",
                    )}
                  >
                    {x.label}
                  </button>
                ))}
              </div>
            </div>
            <div id="back-voice" role="tabpanel" aria-label={v.label} className="w-full max-w-[420px] lg:justify-self-end">
              <AnimatePresence mode="wait" initial={false}>
                <m.div
                  key={v.id}
                  initial={{ opacity: 0, y: 10 }}
                  animate={{ opacity: 1, y: 0 }}
                  exit={{ opacity: 0, y: -8 }}
                  transition={{ duration: 0.25, ease: [0.22, 1, 0.36, 1] }}
                  // A notification is opaque on a phone: on the black page the
                  // card's own 90% white would let the black through and dim
                  // its grey line below 4.5:1, so each card is drawn solid.
                  className="space-y-2.5 text-ink [&>div]:bg-white"
                >
                  <Notice title="Bayes' rule" body={v.nudge} time="16:10" />
                  <Notice title="This evening" body={v.evening} time="22:30" />
                </m.div>
              </AnimatePresence>
              <p className="mt-4 text-xs text-faint">Real lines Saekhi writes, in each voice.</p>
            </div>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
