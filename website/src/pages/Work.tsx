import { useState } from "react";
import { ArrowUp, Check } from "lucide-react";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import { SITE_LINKS } from "@/components/site/Page";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { SHELVES, type Roadmap } from "@/content/roadmaps.gen";
import { BUILDING, COMING, EVERYTHING, EVERYTHING_COUNT } from "@/content/home";
import {
  BUILT,
  BUILT_BUILDING,
  CARD_COUNT,
  CORE_TESTS,
  EXPLAIN,
  FOR_ENGINEERS,
  FOR_MANAGERS,
  LOAD,
  ROADMAP_COUNT,
  SLIPS,
  STEP_COUNT,
} from "@/content/work";

/**
 * saekhi.com/work - for engineers and managers.
 *
 * The owner, 19 Nov 2026: first "Make the website looks as if it's gold mine
 * for engineers and managers", then "add some creativity explain more what we
 * do and how important we are for our user", and then, of the glass and frost
 * version: "Something that explains everything and make viewer think how
 * urgently they need it don't make it frost or app like we will change apps
 * theme and styles too".
 *
 * So this page is set like a long editorial read, in the site's ink and paper
 * only: big type, thin rules, numbered chapters, one dark band. No glass, no
 * frost, no glows, no drawn phones, nothing borrowed from the app's look. It
 * explains everything (all of EVERYTHING, group by group) and lets the reader
 * find the urgency in their own week (the checklist), with the research under
 * it. Nothing is claimed past the beta.
 */

const CHAPTERS = [
  { id: "week", n: "01", title: "Does this sound like your week?" },
  { id: "cost", n: "02", title: "What it's costing you" },
  { id: "all", n: "03", title: "What Saekhi does, all of it" },
  { id: "field", n: "04", title: "Your field, mapped" },
  { id: "built", n: "05", title: "How it's built" },
];

export default function Work() {
  return (
    <>
      <Nav links={SITE_LINKS} cta={{ href: "/#join", label: "Join the waitlist" }} />
      <main id="main" className="bg-background">
        <Hero />
        <Week />
        <Cost />
        <All />
        <Field />
        <Built />
        <Close />
      </main>
      <Footer />
    </>
  );
}

function Chapter({ n, title, id, dark }: { n: string; title: string; id: string; dark?: boolean }) {
  return (
    <div className={cn("flex items-baseline gap-5 border-t pt-6", dark ? "border-background/25" : "border-foreground/20")}>
      <span className={cn("text-sm font-semibold tabular-nums", dark ? "text-background/60" : "text-primary")}>{n}</span>
      <h2 id={id} className="text-sm font-semibold uppercase tracking-[0.18em]">
        {title}
      </h2>
    </div>
  );
}

function Hero() {
  return (
    <section className="pb-16 pt-32 md:pb-24 md:pt-44">
      <div className="container">
        <p className="text-sm font-semibold uppercase tracking-[0.18em] text-primary">For engineers and managers</p>
        <h1 className="mt-6 max-w-5xl font-display text-[3.1rem] leading-[0.95] tracking-[-0.035em] [font-weight:400] sm:text-[4.4rem] md:text-[6.2rem]">
          Your job is the work. Everything else keeps landing on you.
        </h1>
        <div className="mt-10 grid gap-10 border-t border-foreground/20 pt-8 md:grid-cols-[1.3fr_1fr] md:gap-16">
          <p className="max-w-2xl text-[1.25rem] leading-relaxed md:text-[1.4rem]">
            Saekhi is a personal assistant on your phone. It catches what comes at you from every app, plans the day around
            your meetings, keeps up when things move, and helps you keep getting better at your field.
          </p>
          <dl className="grid grid-cols-3 gap-4 self-end">
            {[
              [EVERYTHING_COUNT, "things it does today"],
              [ROADMAP_COUNT, "roadmaps for your field"],
              [0, "ads or trackers"],
            ].map(([n, label]) => (
              <div key={label as string}>
                <dd className="font-display text-[2.6rem] leading-none tabular-nums md:text-[3.2rem]">{n}</dd>
                <dt className="mt-2 text-sm leading-snug text-muted-foreground">{label}</dt>
              </div>
            ))}
          </dl>
        </div>
        <nav aria-label="Chapters" className="mt-14">
          <ol className="grid gap-x-8 sm:grid-cols-2 lg:grid-cols-5">
            {CHAPTERS.map((c) => (
              <li key={c.id} className="border-t border-foreground/15">
                <a href={`#${c.id}`} className="group flex items-baseline gap-3 py-3 text-[0.95rem] hover:text-primary">
                  <span className="tabular-nums text-muted-foreground group-hover:text-primary">{c.n}</span>
                  {c.title}
                </a>
              </li>
            ))}
          </ol>
        </nav>
      </div>
    </section>
  );
}

function Week() {
  const [ticked, setTicked] = useState<Set<string>>(new Set());
  const toggle = (id: string) =>
    setTicked((t) => {
      const next = new Set(t);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  const n = ticked.size;

  return (
    <section aria-labelledby="week" className="py-16 md:py-24">
      <div className="container">
        <Chapter n="01" title="Does this sound like your week?" id="week" />
        <div className="mt-10 grid gap-8 lg:grid-cols-[1fr_1.6fr] lg:gap-16">
          <div>
            <p className="font-display text-[2.4rem] leading-[1.02] tracking-[-0.02em] md:text-[3.4rem]">
              Tick what happened to you in the last seven days.
            </p>
            <p className="mt-6 max-w-md text-lg leading-relaxed text-muted-foreground">
              Be honest. Each one is small. Together they are most of what makes a week feel out of your hands.
            </p>
            <div className="mt-10 border-t border-foreground/20 pt-6 lg:sticky lg:top-28" aria-live="polite">
              <p className="font-display text-[5rem] leading-none tabular-nums md:text-[6.5rem]">
                {n}
                <span className="text-muted-foreground/50">/{SLIPS.length}</span>
              </p>
              <p className="mt-4 max-w-sm text-lg leading-snug">
                {n === 0
                  ? "Nothing ticked yet."
                  : n === 1
                    ? "One this week. Saekhi already handles it."
                    : `${n} this week, and Saekhi already handles every one of them.`}
              </p>
            </div>
          </div>
          <ul className="border-b border-foreground/20">
            {SLIPS.map((s) => {
              const on = ticked.has(s.id);
              return (
                <li key={s.id} className="border-t border-foreground/20">
                  <button
                    type="button"
                    aria-pressed={on}
                    onClick={() => toggle(s.id)}
                    className="group grid w-full grid-cols-[auto_1fr] gap-4 py-5 text-left md:gap-6"
                  >
                    <span
                      className={cn(
                        "mt-1 grid h-6 w-6 place-items-center border-2 transition-colors",
                        on ? "border-foreground bg-foreground text-background" : "border-foreground/40 group-hover:border-foreground",
                      )}
                      aria-hidden="true"
                    >
                      {on && <Check className="h-4 w-4" strokeWidth={3} />}
                    </span>
                    <span>
                      <span className={cn("block text-[1.2rem] font-medium leading-snug md:text-[1.35rem]", on && "line-through decoration-primary decoration-2")}>
                        {s.slip}
                      </span>
                      <span
                        className={cn(
                          "mt-2 block text-[0.98rem] leading-relaxed transition-colors",
                          on ? "text-foreground" : "text-muted-foreground/70",
                        )}
                      >
                        <span className={cn("font-semibold", on ? "text-primary" : "")}>{s.feature}.</span> {s.answer}
                      </span>
                    </span>
                  </button>
                </li>
              );
            })}
          </ul>
        </div>
      </div>
    </section>
  );
}

function Cost() {
  return (
    <section aria-labelledby="cost" className="bg-foreground py-16 text-background md:py-24">
      <div className="container">
        <Chapter n="02" title="What it's costing you" id="cost" dark />
        <p className="mt-10 max-w-4xl font-display text-[2.4rem] leading-[1.02] tracking-[-0.02em] md:text-[3.6rem]">
          It isn't you. A working day asks your head to be a calendar, an inbox, a to-do list and a memory, while you do the
          actual work.
        </p>
        <ol className="mt-14">
          {LOAD.map((l) => (
            <li key={l.value} className="grid gap-4 border-t border-background/20 py-8 md:grid-cols-[minmax(0,22rem)_1fr] md:gap-12">
              <p className="font-display text-[4.2rem] leading-[0.9] tracking-[-0.03em] md:text-[6rem]">{l.value}</p>
              <div>
                <p className="text-[1.25rem] leading-relaxed">{l.label}</p>
                <p className="mt-4 text-[1.1rem] font-semibold leading-snug">{l.answer}</p>
                <p className="mt-4 text-sm text-background/60">
                  {l.source}{" "}
                  <a href={l.href} className="underline underline-offset-2" rel="noopener">
                    {l.site}
                  </a>
                </p>
              </div>
            </li>
          ))}
        </ol>
        <p className="border-t border-background/20 pt-8 text-lg text-background/80">
          No study of Saekhi exists yet, so this page never says how many hours it saves you. It says what it does.
        </p>
      </div>
    </section>
  );
}

function All() {
  return (
    <section aria-labelledby="all" className="py-16 md:py-24">
      <div className="container">
        <Chapter n="03" title="What Saekhi does, all of it" id="all" />
        <p className="mt-10 max-w-4xl font-display text-[2.4rem] leading-[1.02] tracking-[-0.02em] md:text-[3.6rem]">
          {EVERYTHING_COUNT} things, every one of them in the beta today.
        </p>
        <div className="mt-14">
          {EVERYTHING.map((g, i) => {
            const e = EXPLAIN[g.id];
            return (
              <article key={g.id} className="grid gap-6 border-t border-foreground/20 py-10 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.4fr)] lg:gap-16">
                <div>
                  <p className="text-sm tabular-nums text-muted-foreground">
                    {String(i + 1).padStart(2, "0")} · {g.items.length} things
                  </p>
                  <h3 className="mt-3 font-display text-[2.2rem] leading-none tracking-[-0.02em] md:text-[2.8rem]">{g.title}</h3>
                  {e && <p className="mt-5 text-[1.1rem] leading-relaxed">{e.lead}</p>}
                  {e?.example && <p className="mt-4 border-l-2 border-primary pl-4 text-[1rem] italic leading-relaxed text-muted-foreground">{e.example}</p>}
                </div>
                <ul className="grid content-start gap-x-8 sm:grid-cols-2">
                  {g.items.map((t) => (
                    <li key={t} className="flex gap-3 border-t border-foreground/10 py-3 text-[0.98rem] leading-snug">
                      <span aria-hidden="true" className="mt-[0.45rem] h-1.5 w-1.5 shrink-0 bg-primary" />
                      {t}
                    </li>
                  ))}
                </ul>
              </article>
            );
          })}
          <div className="grid gap-10 border-t border-foreground/20 py-10 md:grid-cols-2">
            <div>
              <h3 className="text-sm font-semibold uppercase tracking-[0.18em]">Building now</h3>
              <p className="mt-2 text-sm text-muted-foreground">Built or being built, and not switched on yet.</p>
              <ul className="mt-5 space-y-3">
                {BUILDING.map((t) => (
                  <li key={t} className="border-t border-foreground/10 pt-3 text-[0.98rem] leading-snug">
                    {t}
                  </li>
                ))}
              </ul>
            </div>
            <div>
              <h3 className="text-sm font-semibold uppercase tracking-[0.18em]">Next</h3>
              <p className="mt-2 text-sm text-muted-foreground">Planned, not started. No dates promised.</p>
              <ul className="mt-5 space-y-3">
                {COMING.map((t) => (
                  <li key={t} className="border-t border-foreground/10 pt-3 text-[0.98rem] leading-snug text-muted-foreground">
                    {t}
                  </li>
                ))}
              </ul>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}

type Who = "all" | "engineers" | "managers";
const WHO: { id: Who; label: string; n: number }[] = [
  { id: "all", label: "All", n: ROADMAP_COUNT },
  { id: "engineers", label: "Engineers", n: FOR_ENGINEERS },
  { id: "managers", label: "Managers", n: FOR_MANAGERS },
];
const cap = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);
/** A phone shows the first few of a shelf and folds the rest; a wider screen shows them all. */
const FIRST = 4;

function Row({ p, fold }: { p: Roadmap; fold?: boolean }) {
  return (
    <li className={cn("grid-cols-[1fr_auto] gap-x-4 border-b border-foreground/10 py-3.5", fold ? "hidden md:grid" : "grid")}>
      <span>
        <span className="block font-semibold leading-snug">{p.name}</span>
        <span className="mt-0.5 block text-sm leading-snug text-muted-foreground">{cap(p.blurb)}.</span>
      </span>
      <span className="text-right text-sm tabular-nums text-muted-foreground">
        {p.steps} steps
        <span className="block">{p.cards} questions</span>
      </span>
    </li>
  );
}

function Field() {
  const [who, setWho] = useState<Who>("all");
  const keep = (p: Roadmap) => who === "all" || (who === "engineers" ? p.engineers : p.managers);
  const shelves = SHELVES.map((s) => ({ ...s, paths: s.paths.filter(keep) })).filter((s) => s.paths.length > 0);

  return (
    <section aria-labelledby="field" className="py-16 md:py-24">
      <div className="container">
        <Chapter n="04" title="Your field, mapped" id="field" />
        <div className="mt-10 grid gap-8 lg:grid-cols-[1.4fr_1fr] lg:items-end">
          <p className="max-w-4xl font-display text-[2.4rem] leading-[1.02] tracking-[-0.02em] md:text-[3.6rem]">
            {ROADMAP_COUNT} roadmaps. {STEP_COUNT.toLocaleString("en-US")} steps. {CARD_COUNT.toLocaleString("en-US")} questions
            that come back before you forget.
          </p>
          <p className="text-lg leading-relaxed text-muted-foreground">
            Each is a map of what stands on what. Follow several at once, and what they share you learn once. From the fallacies
            of distributed computing to the balance sheet.
          </p>
        </div>

        <div role="group" aria-label="Show roadmaps for" className="mt-10 flex flex-wrap gap-2">
          {WHO.map((w) => (
            <button
              key={w.id}
              type="button"
              aria-pressed={w.id === who}
              onClick={() => setWho(w.id)}
              className={cn(
                "min-h-11 border px-4 py-2 text-sm font-medium transition-colors",
                w.id === who ? "border-foreground bg-foreground text-background" : "border-foreground/30 hover:border-foreground",
              )}
            >
              {w.label} <span className="tabular-nums opacity-60">{w.n}</span>
            </button>
          ))}
        </div>

        <div className="mt-10 space-y-12">
          {shelves.map((s) => (
            <div key={s.id}>
              <div className="flex flex-wrap items-baseline justify-between gap-x-6 gap-y-1 border-t-2 border-foreground pt-4">
                <h3 className="font-display text-[1.9rem] leading-tight">
                  {s.title} <span className="align-middle font-sans text-sm tabular-nums text-muted-foreground">{s.paths.length}</span>
                </h3>
                <p className="text-sm text-muted-foreground">{s.line}</p>
              </div>
              <ul className="mt-2 grid gap-x-10 md:grid-cols-2">
                {s.paths.map((p, i) => (
                  <Row key={p.id} p={p} fold={i >= FIRST} />
                ))}
              </ul>
              {s.paths.length > FIRST && (
                <details className="group md:hidden [&_summary::-webkit-details-marker]:hidden">
                  <summary className="cursor-pointer list-none py-3 text-sm font-semibold text-primary">
                    <span className="group-open:hidden">{s.paths.length - FIRST} more</span>
                    <span className="hidden group-open:inline">Fewer</span>
                  </summary>
                  <ul>
                    {s.paths.slice(FIRST).map((p) => (
                      <Row key={p.id} p={p} />
                    ))}
                  </ul>
                </details>
              )}
            </div>
          ))}
        </div>
        <p className="mt-10 text-sm text-muted-foreground">
          Counted from the roadmaps the beta downloads. Exams, medicine, UPSC and the polymath shelves bring the library to 83.
        </p>
      </div>
    </section>
  );
}

function Built() {
  return (
    <section aria-labelledby="built" className="py-16 md:py-24">
      <div className="container">
        <Chapter n="05" title="How it's built" id="built" />
        <p className="mt-10 max-w-4xl font-display text-[2.4rem] leading-[1.02] tracking-[-0.02em] md:text-[3.6rem]">
          For the engineers reading this: what's actually in it.
        </p>
        <p className="mt-4 text-lg text-muted-foreground">
          {CORE_TESTS.count} tests on the core, green on {CORE_TESTS.on}.
        </p>
        <ol className="mt-12 grid gap-x-16 md:grid-cols-2">
          {BUILT.map((b, i) => (
            <li key={b.title} className="grid grid-cols-[auto_1fr] gap-5 border-t border-foreground/20 py-7">
              <span className="font-display text-[2rem] leading-none tabular-nums text-primary">{i + 1}</span>
              <div>
                <h3 className="text-[1.2rem] font-semibold leading-snug">{b.title}</h3>
                <p className="mt-2 leading-relaxed text-muted-foreground">{b.body}</p>
              </div>
            </li>
          ))}
        </ol>
        <div className="border-t border-foreground/20 pt-6">
          <h3 className="text-sm font-semibold uppercase tracking-[0.18em]">Building now</h3>
          <ul className="mt-4 space-y-2">
            {BUILT_BUILDING.map((t) => (
              <li key={t} className="leading-relaxed text-muted-foreground">
                {t}
              </li>
            ))}
          </ul>
        </div>
      </div>
    </section>
  );
}

function Close() {
  return (
    <section aria-label="Join" className="bg-foreground py-20 text-background md:py-28">
      <div className="container">
        <p className="max-w-5xl font-display text-[2.8rem] leading-[0.98] tracking-[-0.03em] md:text-[5rem]">
          The follow-up, the date in the screenshot, the yes you'll wish you'd weighed: next week brings them too.
        </p>
        <div className="mt-12 flex flex-col gap-6 border-t border-background/25 pt-8 md:flex-row md:items-center md:justify-between">
          <p className="text-lg text-background/80">Android 13 or newer. Free during the beta. No account needed.</p>
          <div className="flex flex-wrap gap-3">
            <Button href="/#join" variant="light" size="lg" arrow>
              Join the waitlist
            </Button>
            <a href="#week" className="inline-flex min-h-11 items-center gap-2 px-2 text-background/80 underline underline-offset-4 hover:text-background">
              <ArrowUp className="h-4 w-4" aria-hidden="true" />
              Back to your week
            </a>
          </div>
        </div>
      </div>
    </section>
  );
}
