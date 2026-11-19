import { Briefcase, Code2 } from "lucide-react";
import { Reveal } from "@/components/site/Reveal";
import { Button } from "@/components/ui/button";
import { SHELVES } from "@/content/roadmaps.gen";
import { CARD_COUNT, ROADMAP_COUNT, STEP_COUNT } from "@/content/work";

// The door from the home page to saekhi.com/work (the owner, 19 Nov 2026:
// "Make the website looks as if it's gold mine for engineers and managers").
// Two halves, as Saekhi has: the working day, and the field mapped. Plain
// ink and rules, no frost, like the page it opens (the owner, 19 Nov 2026).
const DAY = [
  "In a meeting? The people you pick hear when you're free.",
  "A new commitment, weighed against your week before you say yes.",
  "What can wait when the day won't fit, and never what's due today.",
];

export function AtWork() {
  return (
    <section id="work" className="lazy-section section" aria-labelledby="work-title">
      <div className="container">
        <Reveal className="border-t-2 border-foreground pt-8">
          <p className="eyebrow">For engineers and managers</p>
          <h2 id="work-title" className="h-section mt-4 max-w-4xl">
            Your job is the work. Everything else keeps landing on you.
          </h2>
          <div className="mt-10 grid gap-8 lg:grid-cols-2 lg:gap-14">
            <div>
              <p className="flex items-center gap-2 font-semibold">
                <Briefcase className="h-4 w-4 text-primary" aria-hidden="true" />
                Around your meetings
              </p>
              <ul className="mt-4 space-y-3 text-[1.02rem] leading-snug text-muted-foreground">
                {DAY.map((t) => (
                  <li key={t} className="border-t border-foreground/10 pt-3">
                    {t}
                  </li>
                ))}
              </ul>
            </div>
            <div>
              <p className="flex items-center gap-2 font-semibold">
                <Code2 className="h-4 w-4 text-primary" aria-hidden="true" />
                {ROADMAP_COUNT} roadmaps, {STEP_COUNT.toLocaleString("en-IN")} steps, {CARD_COUNT.toLocaleString("en-IN")} questions
              </p>
              <ul className="mt-4 flex flex-wrap gap-2">
                {SHELVES.map((s) => (
                  <li key={s.id} className="border border-foreground/20 px-3 py-1.5 text-sm">
                    {s.title} <span className="tabular-nums text-muted-foreground">{s.paths.length}</span>
                  </li>
                ))}
              </ul>
              <p className="mt-4 text-sm text-muted-foreground">
                From the fallacies of distributed computing to the balance sheet.
              </p>
            </div>
          </div>
          <div className="mt-10">
            <Button href="/work" size="lg" arrow>
              Read what it does for you
            </Button>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
