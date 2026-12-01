import { SkyShell, JoinLine, Px, PageScene, NextChapter } from "@/components/sky/Sky";
import { GROUP_PIXEL } from "@/content/pixels";
import { SHELVES, type Roadmap } from "@/content/roadmaps.gen";
import { BUILDING, COMING, EVERYTHING, EVERYTHING_COUNT } from "@/content/home";
import { BUILT, BUILT_BUILDING, CARD_COUNT, CORE_TESTS, EXPLAIN, FOR_ENGINEERS, FOR_MANAGERS, LOAD, ROADMAP_COUNT, SLIPS, STEP_COUNT } from "@/content/work";

/**
 * saekhi.com/work - for engineers and managers. The words are the 19 Nov 2026
 * editorial read's, chapter for chapter (the owner then: "Something that
 * explains everything and make viewer think how urgently they need it"); since
 * 1 Dec 2026 it is set in the home page's world (the owner: "the other pages
 * are also super cool just like this landing page"): the sky behind it, white
 * type, the one material for the checklist. The checklist and the roadmap
 * filter are plain script (src/entries/work.js); without it the page reads
 * whole.
 */

const CHAPTERS = [
  { id: "week", n: "1", title: "Does this sound like your week?" },
  { id: "cost", n: "2", title: "What it's costing you" },
  { id: "all", n: "3", title: "What Saekhi does, all of it" },
  { id: "field", n: "4", title: "Your field, mapped" },
  { id: "built", n: "5", title: "How it's built" },
];
const cap = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);
const FIRST = 4;

function Chapter({ n, title, id }: { n: string; title: string; id: string }) {
  return <p className="chap" id={id}><span>{n}</span>{title}</p>;
}

function Row({ p, fold }: { p: Roadmap; fold?: boolean }) {
  return (
    <li className={fold ? "fold" : undefined} data-eng={p.engineers ? "1" : undefined} data-mgr={p.managers ? "1" : undefined}>
      <span><b>{p.name}</b><small>{cap(p.blurb)}.</small></span>
      <span className="num">{p.steps} steps<br />{p.cards} questions</span>
    </li>
  );
}

export default function Work() {
  return (
    <SkyShell current="/work">
      <section className="phead">
        <div className="w">
          <p className="kicker">For engineers and managers</p>
          <h1>Your job is the work. Everything else keeps landing on you.</h1>
          <div className="whead">
            <p className="lead">Saekhi is a personal assistant on your phone. It catches what comes at you from every app, plans the day around your meetings, keeps up when things move, and helps you keep getting better at your field.</p>
            <dl className="stats">
              {([[EVERYTHING_COUNT, "things it does today"], [ROADMAP_COUNT, "roadmaps for your field"], [0, "ads or trackers"]] as [number, string][]).map(([n, label]) => (
                <div key={label}><dd>{n}</dd><dt>{label}</dt></div>
              ))}
            </dl>
          </div>
          <nav className="chapters" aria-label="Chapters">
            <ol>{CHAPTERS.map((c) => <li key={c.id}><a href={`#${c.id}`}><span>{c.n}</span>{c.title}</a></li>)}</ol>
          </nav>
        </div>
      </section>

      <PageScene name="work" label="Someone at a desk keeps building their tower of work while pings rain down; Saekhi's eaglet catches each one and sorts it into the week" />

      <section className="wsec" aria-labelledby="week">
        <div className="w">
          <Chapter n="1" title="Does this sound like your week?" id="week" />
          <div className="weekgrid">
            <div>
              <h2>Tick what happened to you in the last seven days.</h2>
              <p className="sub">Be honest. Each one is small. Together they are most of what makes a week feel out of your hands.</p>
              <div className="tally" aria-live="polite">
                <p className="big"><b id="tickN">0</b><span>/{SLIPS.length}</span></p>
                <p id="tickLine">Nothing ticked yet.</p>
              </div>
            </div>
            <ul className="slips cube" id="slips">
              {SLIPS.map((s) => (
                <li key={s.id}>
                  <button type="button" aria-pressed="false" data-id={s.id}>
                    <i aria-hidden="true" />
                    <span><b>{s.slip}</b><small><strong>{s.feature}.</strong> {s.answer}</small></span>
                  </button>
                </li>
              ))}
            </ul>
          </div>
        </div>
      </section>

      <section className="wsec" aria-labelledby="cost">
        <div className="w">
          <Chapter n="2" title="What it's costing you" id="cost" />
          <h2>It isn't you. A working day asks your head to be a calendar, an inbox, a to-do list and a memory, while you do the actual work.</h2>
          <ol className="load">
            {LOAD.map((l) => (
              <li key={l.value}>
                <p className="v">{l.value}</p>
                <div>
                  <p>{l.label}</p>
                  <p className="ans">{l.answer}</p>
                  <p className="src">{l.source} <a href={l.href} rel="noopener">{l.site}</a></p>
                </div>
              </li>
            ))}
          </ol>
          <p className="note2">No study of Saekhi exists yet, so this page never says how many hours it saves you. It says what it does.</p>
        </div>
      </section>

      <section className="wsec" aria-labelledby="all">
        <div className="w">
          <Chapter n="3" title="What Saekhi does, all of it" id="all" />
          <h2>{EVERYTHING_COUNT} things, every one of them in the beta today.</h2>
          <div className="groupsx">
            {EVERYTHING.map((g, i) => {
              const e = EXPLAIN[g.id];
              return (
                <article key={g.id}>
                  <div>
                    <Px name={GROUP_PIXEL[g.id] ?? "catch"} />
                    <p className="gn">{i + 1}. {g.items.length} things</p>
                    <h3>{g.title}</h3>
                    {e && <p>{e.lead}</p>}
                    {e?.example && <p className="eg">{e.example}</p>}
                  </div>
                  <ul>{g.items.map((t) => <li key={t}>{t}</li>)}</ul>
                </article>
              );
            })}
          </div>
          <div className="road2">
            <div><h3>Building now</h3><p className="hint">Built or being built, and not switched on yet.</p><ul>{BUILDING.map((t) => <li key={t}>{t}</li>)}</ul></div>
            <div><h3>Next</h3><p className="hint">Planned, not started. No dates promised.</p><ul className="dim">{COMING.map((t) => <li key={t}>{t}</li>)}</ul></div>
          </div>
        </div>
      </section>

      <section className="wsec" aria-labelledby="field">
        <div className="w">
          <Chapter n="4" title="Your field, mapped" id="field" />
          <div className="fieldhead">
            <h2>{ROADMAP_COUNT} roadmaps. {STEP_COUNT.toLocaleString("en-US")} steps. {CARD_COUNT.toLocaleString("en-US")} questions that come back before you forget.</h2>
            <p className="sub">Each is a map of what stands on what. Follow several at once, and what they share you learn once. From the fallacies of distributed computing to the balance sheet.</p>
          </div>
          <div className="who2" role="group" aria-label="Show roadmaps for" id="who2">
            <button type="button" aria-pressed="true" data-who="all">All <span>{ROADMAP_COUNT}</span></button>
            <button type="button" aria-pressed="false" data-who="eng">Engineers <span>{FOR_ENGINEERS}</span></button>
            <button type="button" aria-pressed="false" data-who="mgr">Managers <span>{FOR_MANAGERS}</span></button>
          </div>
          <div className="shelves" id="shelves">
            {SHELVES.map((s) => (
              <div className="shelf" key={s.id}>
                <div className="sh"><h3>{s.title} <span>{s.paths.length}</span></h3><p>{s.line}</p></div>
                <ul>{s.paths.map((p, i) => <Row key={p.id} p={p} fold={i >= FIRST} />)}</ul>
                {s.paths.length > FIRST && <button type="button" className="morebtn">{s.paths.length - FIRST} more</button>}
              </div>
            ))}
          </div>
          <p className="note2">Counted from the roadmaps the beta downloads. Exams, medicine, UPSC and the polymath shelves bring the library to 83.</p>
        </div>
      </section>

      <section className="wsec" aria-labelledby="built">
        <div className="w">
          <Chapter n="5" title="How it's built" id="built" />
          <h2>For the engineers reading this: what's actually in it.</h2>
          <p className="sub">{CORE_TESTS.count} tests on the core, green on {CORE_TESTS.on}.</p>
          <ol className="built">
            {BUILT.map((b, i) => (
              <li key={b.title}><span>{i + 1}</span><div><h3>{b.title}</h3><p>{b.body}</p></div></li>
            ))}
          </ol>
          <div className="road2 one"><div><h3>Building now</h3><ul>{BUILT_BUILDING.map((t) => <li key={t}>{t}</li>)}</ul></div></div>
        </div>
      </section>

      <NextChapter href="/privacy" name="privacy" title="Your data stays yours" line="What you keep goes into your phone and stays; something leaves only when you say." />

      <JoinLine
        line="The follow-up, the date in the screenshot, the yes you'll wish you'd weighed: next week brings them too."
        sub={<>Android 13 or newer. Free during the beta. No account needed. <a className="link" href="#week">Back to your week</a></>}
      />
    </SkyShell>
  );
}
