import { useState } from "react";
import { ArrowUp } from "lucide-react";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import { SITE_LINKS, StillPicture } from "@/components/site/Page";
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
 * So this page is a long editorial read: big type, hairline rules, numbered
 * chapters. It explains everything (all of EVERYTHING, group by group) and
 * lets the reader find the urgency in their own week (the checklist), with
 * the research under it. Nothing is claimed past the beta.
 *
 * Since 4 Dec 2026 it wears the home page's look (src/film/film.css, the
 * page after the film): it opens on its still from the film, then black
 * ground, ivory type, Newsreader headlines set light, and each chapter a
 * section under a hairline, as the home page's are. The cost of a working
 * day sits on one stone band. Gold is only for what Saekhi does: a gold dot
 * beside each thing in the beta, beside each answer in the research, and on
 * a slip once the reader ticks it, because Saekhi handles it. What is not
 * switched on yet (Building now, Next) is a hollow ivory ring. No glass, no
 * frost, no glows past the film's own, no drawn phones, no boxes for the sake
 * of boxes.
 */

const CHAPTERS = [
  { id: "week", n: "01", title: "Does this sound like your week?" },
  { id: "cost", n: "02", title: "What it's costing you" },
  { id: "all", n: "03", title: "What Saekhi does, all of it" },
  { id: "field", n: "04", title: "Your field, mapped" },
  { id: "built", n: "05", title: "How it's built" },
];

// The film's measures (film.css), so the chapters read as the home page's sections do.
/** section.after: generous space, a hairline above. */
const SECTION = "border-t py-[clamp(84px,14vh,160px)]";
/** .lede: the chapter's headline, Newsreader set light. */
const LEDE = "font-display h-section max-w-[16em] text-balance";
/** .sub: the line under it. */
const SUB = "mt-[18px] max-w-[36rem] text-[clamp(16px,1.3vw,18px)] leading-[1.55] text-muted-foreground";
/** A line of type in Newsreader at its text size, as the film's cards, promises and questions are set. */
const LINE = "font-display font-normal tracking-[-0.005em] [font-variation-settings:'opsz'_24]";
/** Small capitals that are not a section's label: the film's .fcard span, in the tertiary ivory. */
const CAPS = "font-sans text-[11.5px] font-medium uppercase leading-[1.2] tracking-[0.24em] text-faint";
/** The gap between a headline and what it heads (film.css .tomorrow .field, .does). */
const AFTER = "mt-[clamp(40px,6vw,72px)]";

/** Done - a thing Saekhi does in the beta today. */
function Dot({ className }: { className?: string }) {
  return <span aria-hidden="true" className={cn("h-1.5 w-1.5 shrink-0 rounded-full bg-gold", className)} />;
}
/** Not yet - built and not switched on, or planned. */
function Ring({ className }: { className?: string }) {
  return (
    <span
      aria-hidden="true"
      className={cn("h-[7px] w-[7px] shrink-0 rounded-full shadow-[inset_0_0_0_1px_rgba(243,237,227,0.8)]", className)}
    />
  );
}

export default function Work() {
  return (
    <>
      <Nav links={SITE_LINKS} cta={{ href: "/#join", label: "Join the waitlist" }} />
      <main id="main">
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

/** A chapter's number and name: the film's small capitals in gold (.kick). */
function Chapter({ n, title, id }: { n: string; title: string; id: string }) {
  return (
    <h2 id={id} className="kick">
      <span className="tabular-nums">{n}</span>
      <span>{title}</span>
    </h2>
  );
}

function Hero() {
  return (
    <>
      <section className="page-still" aria-labelledby="work-title">
        <StillPicture name="work" />
        <div className="shade" aria-hidden="true" />
        <div className="words">
          <p className="kick">For engineers and managers</p>
          <h1 id="work-title">Your job is the work. Everything else keeps landing on you.</h1>
          <p className="lede">
            Saekhi is a personal assistant on your phone. It catches what comes at you from every app, plans the day around
            your meetings, keeps up when things move, and helps you keep getting better at your field.
          </p>
        </div>
      </section>
      <div className="pb-[clamp(84px,14vh,160px)] pt-[clamp(36px,5vw,60px)]">
        <div className="container">
          <dl className="grid grid-cols-3 gap-x-[clamp(16px,4vw,64px)]">
            {[
              [EVERYTHING_COUNT, "things it does today"],
              [ROADMAP_COUNT, "roadmaps for your field"],
              [0, "ads or trackers"],
            ].map(([n, label]) => (
              <div key={label as string} className="border-t pt-[22px]">
                <dd className="font-display text-[clamp(40px,5.2vw,72px)] leading-none tabular-nums">{n}</dd>
                <dt className="mt-3 text-[clamp(14px,1.2vw,15.5px)] leading-snug text-muted-foreground">{label}</dt>
              </div>
            ))}
          </dl>
          <nav aria-label="Chapters" className={AFTER}>
            <ol className="grid gap-x-[clamp(28px,4vw,64px)] sm:grid-cols-2 lg:grid-cols-5">
              {CHAPTERS.map((c) => (
                <li key={c.id} className="border-t">
                  <a
                    href={`#${c.id}`}
                    className="group flex items-baseline gap-3 py-[18px] text-[15.5px] leading-snug text-muted-foreground no-underline transition-colors duration-300 hover:text-foreground"
                  >
                    <span className="tabular-nums text-faint transition-colors duration-300 group-hover:text-foreground">{c.n}</span>
                    {c.title}
                  </a>
                </li>
              ))}
            </ol>
          </nav>
        </div>
      </div>
    </>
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
    <section aria-labelledby="week" className={SECTION}>
      <div className="container">
        <Chapter n="01" title="Does this sound like your week?" id="week" />
        <div className="mt-[18px] grid gap-12 lg:grid-cols-[1fr_1.5fr] lg:gap-[clamp(36px,6vw,88px)]">
          <div>
            <p className={LEDE}>Tick what happened to you in the last seven days.</p>
            <p className={SUB}>
              Be honest. Each one is small. Together they are most of what makes a week feel out of your hands.
            </p>
            <div className="mt-10 border-t pt-6 lg:sticky lg:top-28" aria-live="polite">
              <p className="font-display text-[clamp(72px,8vw,112px)] leading-none tabular-nums">
                {n}
                <span className="text-faint">/{SLIPS.length}</span>
              </p>
              <p className="mt-4 max-w-sm text-[clamp(16px,1.3vw,18px)] leading-snug">
                {n === 0
                  ? "Nothing ticked yet."
                  : n === 1
                    ? "One this week. Saekhi already handles it."
                    : `${n} this week, and Saekhi already handles every one of them.`}
              </p>
            </div>
          </div>
          {/* Each slip is a hollow ring, as what lands on someone is in the film; ticked, it turns
              to the gold dot of what Saekhi did, and the answer under it comes up to full ivory. */}
          <ul className="border-b lg:mt-[18px]">
            {SLIPS.map((s) => {
              const on = ticked.has(s.id);
              return (
                <li key={s.id} className="border-t">
                  <button
                    type="button"
                    aria-pressed={on}
                    onClick={() => toggle(s.id)}
                    className="group grid w-full grid-cols-[12px_1fr] gap-x-4 py-[22px] text-left md:gap-x-6"
                  >
                    <span
                      aria-hidden="true"
                      className={cn(
                        "mt-[0.6em] h-3 w-3 rounded-full transition-[background-color,box-shadow] duration-300",
                        on
                          ? "bg-gold shadow-[0_0_12px_2px_rgba(242,184,102,0.75)]"
                          : "shadow-[inset_0_0_0_1px_rgba(243,237,227,0.55)] group-hover:shadow-[inset_0_0_0_1px_rgba(243,237,227,0.9)]",
                      )}
                    />
                    <span>
                      <span
                        className={cn(
                          LINE,
                          "block text-[clamp(20px,1.9vw,25px)] leading-[1.25] transition-colors duration-300",
                          on && "text-muted-foreground line-through decoration-foreground/40 decoration-1",
                        )}
                      >
                        {s.slip}
                      </span>
                      <span
                        className={cn(
                          "mt-2 block text-[15.5px] leading-relaxed transition-colors duration-300",
                          on ? "text-foreground" : "text-muted-foreground",
                        )}
                      >
                        <span className={cn("font-medium", on ? "text-gold" : "text-foreground")}>{s.feature}.</span> {s.answer}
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
    <section aria-labelledby="cost" className={cn(SECTION, "bg-surface")}>
      <div className="container">
        <Chapter n="02" title="What it's costing you" id="cost" />
        <p className={cn(LEDE, "mt-[18px] max-w-[18em]")}>
          It isn't you. A working day asks your head to be a calendar, an inbox, a to-do list and a memory, while you do the
          actual work.
        </p>
        <ol className={AFTER}>
          {LOAD.map((l) => (
            <li
              key={l.value}
              className="grid gap-5 border-t py-[clamp(28px,4vw,44px)] md:grid-cols-[minmax(0,22rem)_1fr] md:gap-12"
            >
              <p className="font-display text-[clamp(56px,7vw,96px)] leading-[0.95]">{l.value}</p>
              <div className="md:pt-2">
                <p className="max-w-[36rem] text-[clamp(17px,1.4vw,20px)] leading-relaxed">{l.label}</p>
                <p className="mt-4 flex max-w-[36rem] items-baseline gap-3 font-medium leading-snug">
                  <Dot className="relative top-[-0.15em]" />
                  <span>{l.answer}</span>
                </p>
                <p className="mt-4 text-[13.5px] leading-relaxed text-faint">
                  {l.source}{" "}
                  <a
                    href={l.href}
                    className="text-muted-foreground underline decoration-gold/50 underline-offset-4 transition-colors hover:text-foreground hover:decoration-gold"
                    rel="noopener"
                  >
                    {l.site}
                  </a>
                </p>
              </div>
            </li>
          ))}
        </ol>
        <p className="border-t pt-8 text-[clamp(16px,1.3vw,18px)] text-muted-foreground">
          No study of Saekhi exists yet, so this page never says how many hours it saves you. It says what it does.
        </p>
      </div>
    </section>
  );
}

function All() {
  return (
    <section aria-labelledby="all" className={SECTION}>
      <div className="container">
        <Chapter n="03" title="What Saekhi does, all of it" id="all" />
        <p className={cn(LEDE, "mt-[18px]")}>{EVERYTHING_COUNT} things, every one of them in the beta today.</p>
        <div className={AFTER}>
          {EVERYTHING.map((g, i) => {
            const e = EXPLAIN[g.id];
            return (
              <article
                key={g.id}
                className="grid gap-8 border-t py-[clamp(36px,5vw,56px)] lg:grid-cols-[minmax(0,1fr)_minmax(0,1.4fr)] lg:gap-16"
              >
                <div>
                  <p className={cn(CAPS, "tabular-nums")}>
                    {String(i + 1).padStart(2, "0")} · {g.items.length} things
                  </p>
                  <h3 className="mt-4 text-[clamp(30px,3.4vw,46px)] leading-[1.05]">{g.title}</h3>
                  {e && <p className="mt-4 max-w-[34rem] leading-relaxed text-muted-foreground">{e.lead}</p>}
                  {e?.example && (
                    <p className={cn(LINE, "mt-6 max-w-[34rem] border-l pl-5 text-[clamp(18px,1.5vw,20px)] leading-[1.4]")}>
                      {e.example}
                    </p>
                  )}
                </div>
                <ul className="grid content-start gap-x-8 sm:grid-cols-2">
                  {g.items.map((t) => (
                    <li key={t} className="flex items-baseline gap-3 border-t py-3 text-[15.5px] leading-snug">
                      <Dot className="relative top-[-0.15em]" />
                      {t}
                    </li>
                  ))}
                </ul>
              </article>
            );
          })}
          <div className="grid gap-12 border-t pt-[clamp(36px,5vw,56px)] md:grid-cols-2 md:gap-16">
            <div>
              <h3 className={CAPS}>Building now</h3>
              <p className="mt-3 text-[15.5px] text-muted-foreground">Built or being built, and not switched on yet.</p>
              <ul className="mt-5">
                {BUILDING.map((t) => (
                  <li key={t} className="flex items-baseline gap-3 border-t py-3 text-[15.5px] leading-snug">
                    <Ring className="relative top-[-0.1em]" />
                    {t}
                  </li>
                ))}
              </ul>
            </div>
            <div>
              <h3 className={CAPS}>Next</h3>
              <p className="mt-3 text-[15.5px] text-muted-foreground">Planned, not started. No dates promised.</p>
              <ul className="mt-5">
                {COMING.map((t) => (
                  <li key={t} className="flex items-baseline gap-3 border-t py-3 text-[15.5px] leading-snug text-muted-foreground">
                    <Ring className="relative top-[-0.1em] opacity-70" />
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
    <li className={cn("grid-cols-[1fr_auto] gap-x-4 border-b py-3.5", fold ? "hidden md:grid" : "grid")}>
      <span>
        <span className="block font-medium leading-snug">{p.name}</span>
        <span className="mt-0.5 block text-sm leading-snug text-muted-foreground">{cap(p.blurb)}.</span>
      </span>
      <span className="text-right text-sm tabular-nums text-faint">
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
    <section aria-labelledby="field" className={SECTION}>
      <div className="container">
        <Chapter n="04" title="Your field, mapped" id="field" />
        <div className="mt-[18px] grid gap-6 lg:grid-cols-[1.4fr_1fr] lg:items-end lg:gap-16">
          <p className={LEDE}>
            {ROADMAP_COUNT} roadmaps. {STEP_COUNT.toLocaleString("en-US")} steps. {CARD_COUNT.toLocaleString("en-US")} questions
            that come back before you forget.
          </p>
          <p className="max-w-[36rem] text-[clamp(16px,1.3vw,18px)] leading-[1.55] text-muted-foreground">
            Each is a map of what stands on what. Follow several at once, and what they share you learn once. From the fallacies
            of distributed computing to the balance sheet.
          </p>
        </div>

        {/* The film's buttons as a choice of three: the one chosen is the ivory fill, the others its hairline. */}
        <div role="group" aria-label="Show roadmaps for" className={cn(AFTER, "flex flex-wrap gap-2")}>
          {WHO.map((w) => (
            <button
              key={w.id}
              type="button"
              aria-pressed={w.id === who}
              onClick={() => setWho(w.id)}
              className={cn("btn min-h-11 gap-2 px-[18px] text-sm font-medium", w.id !== who && "line")}
            >
              {w.label} <span className="tabular-nums opacity-60">{w.n}</span>
            </button>
          ))}
        </div>

        <div className="mt-12 space-y-14">
          {shelves.map((s) => (
            <div key={s.id}>
              <div className="flex flex-wrap items-baseline justify-between gap-x-6 gap-y-1 border-t border-foreground/30 pt-5">
                <h3 className="text-[1.9rem] leading-tight">
                  {s.title} <span className="align-middle font-sans text-sm tabular-nums tracking-normal text-faint">{s.paths.length}</span>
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
                  <summary className="cursor-pointer list-none py-3 text-sm font-medium underline decoration-gold/50 underline-offset-4 transition-colors hover:decoration-gold">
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
        <p className="mt-12 text-sm text-faint">
          Counted from the roadmaps the beta downloads. Exams, medicine, UPSC and the polymath shelves bring the library to 83.
        </p>
      </div>
    </section>
  );
}

function Built() {
  return (
    <section aria-labelledby="built" className={SECTION}>
      <div className="container">
        <Chapter n="05" title="How it's built" id="built" />
        <p className={cn(LEDE, "mt-[18px]")}>For the engineers reading this: what's actually in it.</p>
        <p className={SUB}>
          {CORE_TESTS.count} tests on the core, green on {CORE_TESTS.on}.
        </p>
        <ol className={cn(AFTER, "grid gap-x-16 md:grid-cols-2")}>
          {BUILT.map((b, i) => (
            <li key={b.title} className="grid grid-cols-[2rem_1fr] gap-4 border-t py-7">
              <span className="font-display text-[2rem] leading-none tabular-nums text-faint">{i + 1}</span>
              <div>
                <h3 className={cn(LINE, "text-[22px] leading-[1.18]")}>{b.title}</h3>
                <p className="mt-2 text-[15.5px] leading-relaxed text-muted-foreground">{b.body}</p>
              </div>
            </li>
          ))}
        </ol>
        <div className="border-t pt-7">
          <h3 className={CAPS}>Building now</h3>
          <ul className="mt-4 space-y-2">
            {BUILT_BUILDING.map((t) => (
              <li key={t} className="flex items-baseline gap-3 leading-relaxed text-muted-foreground">
                <Ring className="relative top-[-0.1em]" />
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
    <section aria-label="Join" className={SECTION}>
      <div className="container">
        {/* The size of the film's own words over a shot (.beat h2): the page's last line. */}
        <p className="max-w-[18em] text-balance font-display text-[clamp(36px,5.2vw,72px)] leading-[1.03]">
          The follow-up, the date in the screenshot, the yes you'll wish you'd weighed: next week brings them too.
        </p>
        <div className={cn(AFTER, "flex flex-col gap-6 border-t pt-8 md:flex-row md:items-center md:justify-between")}>
          <p className="text-[clamp(16px,1.3vw,18px)] text-muted-foreground">
            Android 13 or newer. Free during the beta. No account needed.
          </p>
          <div className="flex flex-wrap gap-3">
            <Button href="/#join" arrow>
              Join the waitlist
            </Button>
            <Button href="#week" variant="ghost">
              <ArrowUp className="h-4 w-4" aria-hidden="true" />
              Back to your week
            </Button>
          </div>
        </div>
      </div>
    </section>
  );
}
