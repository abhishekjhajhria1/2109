import { ChaosToPlan } from "@/components/site/ChaosToPlan";
import { Hand } from "@/components/site/Notebook";
import { Reveal } from "@/components/site/Reveal";
import { Status } from "@/components/ui/badge";

/*
 * Your day, sorted (the notebook rebuild, 30 Oct 2026). The student at the
 * desk with everything coming at them - the show that used to be the hero -
 * beside the day written down like a diary, the times in the red margin.
 * Every line works in the beta today (the brief, keeping from a share, dates
 * read from a screenshot, the ring at the routine's hour, the look-back);
 * re-planning when one thing moves is Next, and says so.
 */
const DIARY = [
  { at: "07:30", what: "A short brief: what's due today, and the one thing to do first." },
  { at: "08:40", what: "“CN quiz shifted to 9” lands in the class group. One tap, and it's in today." },
  { at: "11:20", what: "A screenshot of the shortlist. The date and the room are read for you." },
  { at: "18:00", what: "It rings for today's step: twenty minutes of Integers, then six cards." },
  { at: "22:30", what: "A look back. Whatever didn't happen moves to tomorrow, without the guilt." },
];

export function Day() {
  return (
    <section id="day" data-loop="" className="lazy-section section overflow-x-clip" aria-labelledby="day-title">
      <div className="container">
        <Reveal className="max-w-2xl">
          <p className="eyebrow">your day</p>
          <h2 id="day-title" className="h-section mt-3">
            A messy day, <span className="accent-word">sorted.</span>
          </h2>
          <p className="lede mt-5">
            Messages, screenshots, notices, things you say out loud. Hand Saekhi anything, from any app, and it lands in
            the right place in your day.
          </p>
        </Reveal>

        <div className="mt-14 grid items-center gap-12 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1fr)] lg:gap-16">
          <Reveal>
            <ol className="border-l-2 border-[hsl(var(--margin)/0.6)]">
              {DIARY.map((d) => (
                <li key={d.at} className="grid grid-cols-[4.5rem_1fr] items-baseline gap-4 py-3 pl-4">
                  <Hand tone="red" className="text-xl font-bold tabular-nums">
                    {d.at}
                  </Hand>
                  <span className="text-[1.05rem] leading-relaxed">{d.what}</span>
                </li>
              ))}
              <li className="grid grid-cols-[4.5rem_1fr] items-baseline gap-4 py-3 pl-4 text-muted-foreground">
                <Status state="next" />
                <span className="leading-relaxed">When one thing moves, the whole day re-plans itself.</span>
              </li>
            </ol>
          </Reveal>
          <ChaosToPlan />
        </div>
      </div>
    </section>
  );
}
