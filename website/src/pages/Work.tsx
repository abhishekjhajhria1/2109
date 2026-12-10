import { useState } from "react";
import { Page } from "@/components/site/Page";
import { Plate } from "@/components/site/Plate";
import { SectionHead } from "@/components/site/Section";
import { Choice } from "@/components/site/Choice";
import { Status as St, stateOf } from "@/components/ui/badge";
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
  PLATES,
  ROADMAP_COUNT,
  SLIPS,
  STEP_COUNT,
} from "@/content/work";
import "./work.css";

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
 * So this page is a long read in five parts: the reader's own week (the
 * slips to tick), what a working day costs, everything the beta does, the
 * roadmaps for their field, and how it is built. Nothing is claimed past
 * what works now; what is being built says so.
 *
 * Since 10 Dec 2026 it wears Plates (dec-site-plates), from the shared parts
 * in index.css: the page head with the work day hung beside it, the slips of
 * paper the home page's pile uses (.raw), the ledger for the cost and the
 * build, Status for every claim, Choice for the filter, the roadmaps plate on
 * mint, and the mint close (.join), which sends the reader to the waitlist on
 * the home page. Its few page-only rules are in work.css. Everything is in the
 * prerendered HTML; ticking a slip is the only thing a script adds.
 */

export default function Work() {
  const w = PLATES.workday;
  return (
    <Page
      eyebrow="For engineers and managers"
      title="Your job is the work. Everything else keeps landing on you."
      current="/work"
      lede={
        <>
          <p>
            Saekhi is a personal assistant on your phone. It catches what comes at you from every app, plans the day around your
            meetings, keeps up when things move, and helps you keep getting better at your field.
          </p>
          <ul className="proof">
            <li>{EVERYTHING_COUNT} things it does today</li>
            <li>{ROADMAP_COUNT} roadmaps for your field</li>
            <li>No ads or trackers</li>
          </ul>
        </>
      }
      plate={
        <Plate name="workday" on="sky" alt={w.alt} eager>
          {w.live} <St end /> {w.building} <St state="building" end />
        </Plate>
      }
    >
      <Week />
      <Cost />
      <All />
      <Field />
      <Built />
      <Close />
    </Page>
  );
}

/** A slip's tilt: a little askew each, as a pile of paper is, never enough to make the words hard to read. */
const TILT = [-1.4, 1, -0.6, 1.3, -1.1, 0.7, -1.3, 0.9, -0.8];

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
  // Only what works now counts as handled; a slip Saekhi is still building is said as such.
  const waiting = SLIPS.filter((s) => ticked.has(s.id) && s.status !== "Works now").length;
  const handled = n - waiting;
  const said =
    n === 0
      ? "Nothing ticked yet."
      : waiting === 0
        ? n === 1
          ? "One this week. Saekhi already handles it."
          : `${n} this week, and Saekhi already handles every one of them.`
        : handled === 0
          ? `${n === 1 ? "One" : n} this week. Saekhi doesn't handle ${n === 1 ? "it" : "them"} yet: that part is Building now.`
          : `${n} this week. Saekhi already handles ${handled} of them; the other ${waiting === 1 ? "is" : `${waiting} are`} Building now.`;

  return (
    <section aria-labelledby="week" className="after wk lazy-section" style={{ containIntrinsicSize: "auto 1500px" }}>
      <div className="container wk-grid">
        <div>
          <SectionHead
            id="week"
            title="Does this sound like your week?"
            lede="Tick what happened to you in the last seven days. Be honest. Each one is small. Together they are most of what makes a week feel out of your hands."
          />
          <div className="wk-tally" aria-live="polite">
            <p className="num">
              {n} <span>of {SLIPS.length}</span>
            </p>
            <p className="said">{said}</p>
          </div>
        </div>
        <ul className="wk-slips">
          {SLIPS.map((s, i) => {
            const on = ticked.has(s.id);
            const live = s.status === "Works now";
            return (
              <li key={s.id}>
                <label className={on ? "raw caught" : "raw"} style={{ ["--rot" as string]: `${TILT[i % TILT.length]}deg` }}>
                  <input
                    type="checkbox"
                    className="sr-only"
                    checked={on}
                    onChange={() => toggle(s.id)}
                    aria-labelledby={`slip-${s.id}`}
                    aria-describedby={`ans-${s.id}`}
                  />
                  <span className="src">
                    {s.feature}
                    <span className="box" aria-hidden="true" />
                  </span>
                  <span className="body" id={`slip-${s.id}`}>
                    {s.slip}
                  </span>
                  <span className="ans" id={`ans-${s.id}`}>
                    {s.answer} <St state={stateOf(s.status)} end />
                  </span>
                  <span className={live ? "tag" : "tag not-yet"} aria-hidden="true">
                    {live ? "Saekhi handles this" : "Not in the beta yet"}
                  </span>
                </label>
              </li>
            );
          })}
        </ul>
      </div>
    </section>
  );
}

function Cost() {
  return (
    <section aria-labelledby="cost" className="after wk-cost lazy-section" style={{ containIntrinsicSize: "auto 1200px" }}>
      <div className="container">
        <SectionHead
          id="cost"
          title="What it's costing you."
          lede="It isn't you. A working day asks your head to be a calendar, an inbox, a to-do list and a memory, while you do the actual work."
        />
        <ol className="ledger">
          {LOAD.map((l) => (
            <li key={l.value}>
              <p>{l.value}</p>
              <div>
                <p className="label">{l.label}</p>
                <p className="ans">{l.answer}</p>
                <p className="src">
                  {l.source}{" "}
                  <a href={l.href} rel="noopener">
                    {l.site}
                  </a>
                </p>
              </div>
            </li>
          ))}
        </ol>
        <p className="fine wk-note">
          No study of Saekhi exists yet, so this page never says how many hours it saves you. It says what it does.
        </p>
      </div>
    </section>
  );
}

function All() {
  return (
    <section aria-labelledby="all" className="after lazy-section" style={{ containIntrinsicSize: "auto 4200px" }}>
      <div className="container">
        <SectionHead id="all" title="What Saekhi does, all of it." lede={`${EVERYTHING_COUNT} things, every one of them in the beta today.`} />
        <div className="wk-groups">
          {EVERYTHING.map((g, i) => {
            const e = EXPLAIN[g.id];
            return (
              <article key={g.id} className="wk-group">
                <div>
                  <p className="kick tabular-nums">
                    {String(i + 1).padStart(2, "0")} · {g.items.length} things
                  </p>
                  <h3>{g.title}</h3>
                  {e && <p className="lead">{e.lead}</p>}
                  {e?.example && <p className="example">{e.example}</p>}
                </div>
                <ul className="wk-list">
                  {g.items.map((t) => (
                    <li key={t}>{t}</li>
                  ))}
                </ul>
              </article>
            );
          })}
          <div className="wk-later">
            <div>
              <h3 className="kick">
                <St state="building" />
              </h3>
              <p className="fine">Built or being built, and not switched on yet.</p>
              <ul className="wk-list" data-s="building">
                {BUILDING.map((t) => (
                  <li key={t}>{t}</li>
                ))}
              </ul>
            </div>
            <div>
              <h3 className="kick">
                <St state="next" />
              </h3>
              <p className="fine">Planned, not started. No dates promised.</p>
              <ul className="wk-list" data-s="next">
                {COMING.map((t) => (
                  <li key={t}>{t}</li>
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
const WHO: { value: Who; label: string }[] = [
  { value: "all", label: `All ${ROADMAP_COUNT}` },
  { value: "engineers", label: `Engineers ${FOR_ENGINEERS}` },
  { value: "managers", label: `Managers ${FOR_MANAGERS}` },
];
const cap = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);
/** A phone shows the first few of a shelf and folds the rest; a wider screen shows them all. */
const FIRST = 4;

function Row({ p, fold }: { p: Roadmap; fold?: boolean }) {
  return (
    <li className={fold ? "hidden md:grid" : "grid"}>
      <span>
        <b>{p.name}</b>
        <span className="blurb">{cap(p.blurb)}.</span>
      </span>
      <span className="count">
        {p.steps} steps
        <span>{p.cards} questions</span>
      </span>
    </li>
  );
}

function Field() {
  const [who, setWho] = useState<Who>("all");
  const keep = (p: Roadmap) => who === "all" || (who === "engineers" ? p.engineers : p.managers);
  const shelves = SHELVES.map((s) => ({ ...s, paths: s.paths.filter(keep) })).filter((s) => s.paths.length > 0);
  const r = PLATES.roadmaps;

  return (
    <section aria-labelledby="field" className="after lazy-section" style={{ containIntrinsicSize: "auto 3200px" }}>
      <div className="container wk-field">
        <SectionHead
          id="field"
          className="wk-field-head"
          title="Your field, mapped."
          lede={`${ROADMAP_COUNT} roadmaps. ${STEP_COUNT.toLocaleString("en-US")} steps. ${CARD_COUNT.toLocaleString("en-US")} questions that come back before you forget. Each is a map of what stands on what. Follow several at once, and what they share you learn once. From the fallacies of distributed computing to the balance sheet.`}
        />
        <div className="wk-field-plate">
          <Plate name="roadmaps" on="mint" alt={r.alt}>
            {r.label} <St end />
          </Plate>
        </div>
        <div className="wk-field-list">
          <Choice label="Show roadmaps for" options={WHO} value={who} onChange={setWho} />
          <div className="wk-shelves">
            {shelves.map((s) => (
              <div key={s.id} className="wk-shelf">
                <div className="shelf-head">
                  <h3>
                    {s.title} <span className="n">{s.paths.length}</span>
                  </h3>
                  <p>{s.line}</p>
                </div>
                <ul className="wk-paths">
                  {s.paths.map((p, i) => (
                    <Row key={p.id} p={p} fold={i >= FIRST} />
                  ))}
                </ul>
                {s.paths.length > FIRST && (
                  <details className="wk-more md:hidden">
                    <summary>
                      <span className="closed">{s.paths.length - FIRST} more</span>
                      <span className="open">Fewer</span>
                    </summary>
                    <ul className="wk-paths">
                      {s.paths.slice(FIRST).map((p) => (
                        <Row key={p.id} p={p} />
                      ))}
                    </ul>
                  </details>
                )}
              </div>
            ))}
          </div>
          <p className="fine">
            Counted from the roadmaps the beta downloads. Exams, medicine, UPSC and the polymath shelves bring the library to 83.
          </p>
        </div>
      </div>
    </section>
  );
}

function Built() {
  return (
    <section aria-labelledby="built" className="after lazy-section" style={{ containIntrinsicSize: "auto 1400px" }}>
      <div className="container">
        <SectionHead
          id="built"
          title="How it's built."
          lede={`For the engineers reading this: what's actually in it. ${CORE_TESTS.count} tests on the core, green on ${CORE_TESTS.on}.`}
        />
        <ol className="ledger">
          {BUILT.map((b) => (
            <li key={b.title}>
              <h3>{b.title}</h3>
              <p>{b.body}</p>
            </li>
          ))}
        </ol>
        <div className="wk-built-next">
          <h3 className="kick">
            <St state="building" />
          </h3>
          <ul className="wk-list" data-s="building">
            {BUILT_BUILDING.map((t) => (
              <li key={t}>{t}</li>
            ))}
          </ul>
        </div>
      </div>
    </section>
  );
}

function Close() {
  return (
    <section aria-labelledby="close-title" className="join wk-join">
      <div className="container join-grid">
        <div>
          <h2 id="close-title">The follow-up, the date in the screenshot, the yes you'll wish you'd weighed: next week brings them too.</h2>
          <p>Android 13 or newer. Free during the beta. No account needed.</p>
        </div>
        <div className="wk-acts">
          <a className="btn" href="/#join">
            Join the waitlist
          </a>
          <a className="btn line" href="#week">
            Back to your week
          </a>
        </div>
      </div>
    </section>
  );
}
