import type { CSSProperties } from "react";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import { Mark } from "@/components/site/Logo";
import { Window } from "@/components/site/Window";
import { Wall } from "@/components/site/Wall";
import { BEATS, CHAPTERS, EVERYTHING_COUNT, HOME, NOTES, type Chapter, type Tile } from "@/content/home";
import { KIND, Shot, fill } from "@/components/site/Plate";
import { Status as St, stateOf } from "@/components/ui/badge";

/**
 * saekhi.com's home page since 10 Dec 2026: the praised mix the owner
 * approved (dec-site-mix). One day is the menu - a strip of five times that
 * stays at the top - and the page is that day: the hero's tomorrow, read by
 * the real core; five chapters, each a bento of tiles with a real screen and
 * one window onto a painted lake at that hour; the part about your phone at
 * night; a wall of everything it does; whose day, as tabs; the questions; and
 * the waitlist as a row of today. At the very end the page lifts off a
 * painted morning (Footer.tsx).
 *
 * Prerendered by React and never hydrated. The page's script
 * (src/entries/home.ts) is plain: the strip, the tomorrow box, the tabs, the
 * waitlist and the windows (src/lib/scenery.ts). Without it every word and
 * every picture is here; the tabs are three panels one under another.
 */

const NAV = [
  { href: "/guide", label: "Guide" },
  { href: "/work", label: "For work" },
  { href: "/privacy", label: "Privacy" },
];

const i = (n: number) => ({ ["--i" as string]: n }) as CSSProperties;

/** A headline in two parts, said as one sentence. */
function Said({ parts }: { parts: string[] }) {
  return (
    <>
      {parts[0]}
      <em>{parts[1]}</em>
    </>
  );
}

/** The day as the menu: five times, each with its kind's square. home.ts marks the one being read and slides the line under it. */
function Strip() {
  return (
    <nav className="strip" aria-label={HOME.strip} data-strip="">
      <ol className="container">
        {CHAPTERS.map((c) => (
          <li key={c.id} style={fill(c.fill)}>
            <a href={`#${c.id}`}>
              <span className="t">
                {c.t}
                <span className="ap">&nbsp;{c.ap}</span>
              </span>
              <span className="v">{c.word}</span>
            </a>
          </li>
        ))}
        <li className="now" aria-hidden="true" />
      </ol>
    </nav>
  );
}

function Hero() {
  const h = HOME.hero;
  const t = HOME.tomorrow;
  return (
    <section className="hero" aria-labelledby="hero-title">
      <div className="container">
        <h1 id="hero-title" className="enter">
          {h.title}
        </h1>
        <div className="hero-grid">
          <div className="copy">
            <p className="lede enter" style={i(1)}>
              {h.lede}
            </p>
            <div className="acts enter" style={i(2)}>
              <a className="btn" href="#join">
                {h.join}
              </a>
              <a className="btn line" href="#catches">
                {h.see}
              </a>
            </div>
          </div>

          {/* Tomorrow, read by the real reader (src/film/tomorrow.js): three lines it already read, and a box for yours. */}
          <div className="sheet tm enter" id="try" style={i(3)}>
            <div className="th">
              <h2 className="dname" id="try-title">
                {t.head}
              </h2>
              <span className="by">{t.by}</span>
            </div>
            <form className="ask" autoComplete="off" aria-labelledby="try-title">
              <label className="sr-only" htmlFor="tmIn">
                {t.label}
              </label>
              <input id="tmIn" type="text" enterKeyHint="done" placeholder={t.placeholder} maxLength={140} spellCheck={false} />
              <button type="submit" className="btn">
                {t.add}
              </button>
            </form>
            <p className="tries">
              <span>{t.or}</span>
              {t.tries.map((x) => (
                <button key={x} type="button" data-try={x}>
                  {x}
                </button>
              ))}
            </p>
            <ol className="day" aria-label={t.listLabel}>
              {t.examples.map((x) => (
                <li key={x.title} data-at={x.at} data-said={x.said}>
                  <i aria-hidden="true" />
                  <span className="when">{x.when}</span>
                  <b>{x.title}</b>
                </li>
              ))}
            </ol>
            <p className="status" aria-live="polite" />
            <p className="small">{t.small}</p>
          </div>
        </div>
        <ul className="proof enter" style={i(4)}>
          {h.proof.map((p, n) => (
            <li key={p} style={fill(CHAPTERS[n % CHAPTERS.length].fill)}>
              {p}
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}

/** A day's row, as the app draws one. */
function Row({ when, title, sub, k, was, changed }: { when: string; title: string; sub: string; k: string; was?: boolean; changed?: boolean }) {
  return (
    <div className={was ? "row was" : "row"} data-changed={changed ? "" : undefined} style={fill(k)}>
      <span className="t">
        {when}
        <span className="kw">{KIND[k]?.word}</span>
      </span>
      <span className="tx">
        <b>{title}</b>
        <span className="sub">{sub}</span>
      </span>
    </div>
  );
}

function SmallTile({ t, c }: { t: Tile; c: Chapter }) {
  if (t.kind === "text")
    return (
      <div className="tile">
        <h3>{t.head}</h3>
        <p>{t.body}</p>
      </div>
    );
  if (t.kind === "list")
    return (
      <div className="tile">
        <h3>{t.head}</h3>
        <ul className="ways">
          {t.items.map((x) => (
            <li key={x}>{x}</li>
          ))}
        </ul>
      </div>
    );
  if (t.kind === "ask")
    return (
      <div className="tile ask-tile">
        <h3>{t.q}</h3>
        <p>{t.a}</p>
      </div>
    );
  if (t.kind === "became")
    return (
      <div className="tile">
        <h3>{t.head}</h3>
        <div className="raw" style={{ ["--rot" as string]: "-1.2deg" } as CSSProperties}>
          <span className="src">{t.slip.src}</span>
          <span className="body notice">{t.slip.body}</span>
        </div>
        <p className="became">{t.became}</p>
        <Row when={t.row.when} title={t.row.title} sub={t.row.sub} k={c.fill === "rose" ? "deadline" : c.fill} />
      </div>
    );
  return (
    <div className="tile swap">
      <h3>{t.head}</h3>
      <Row when={t.was.when} title={t.was.title} sub={t.was.sub} k="exercise" was />
      <Row when={t.now.when} title={t.now.title} sub={t.now.sub} k="exercise" changed />
    </div>
  );
}

/** Two notifications, drawn with the page's own type: the app's notifications are Android's own, so there is no screen of them to hang. */
function Notes() {
  return (
    <div className="notes">
      {NOTES.map((n) => (
        <div key={n.title} className="notif">
          <div className="app">
            <Mark />
            <span>Saekhi</span>
            <span>{n.when}</span>
          </div>
          <b>{n.title}</b>
          <p>{n.body}</p>
          {n.acts.length > 0 && (
            <div className="acts" aria-hidden="true">
              {n.acts.map((a) => (
                <span key={a}>{a}</span>
              ))}
            </div>
          )}
        </div>
      ))}
    </div>
  );
}

function ChapterSection({ c }: { c: Chapter }) {
  const beat = BEATS.find((b) => b.screen === c.beat);
  const b = c.big;
  return (
    <section id={c.id} className="ch" style={fill(c.fill)} aria-labelledby={`${c.id}-title`}>
      <span className="clock">
        {c.t} {c.ap}
      </span>
      <header className="ch-head">
        <h2 id={`${c.id}-title`}>{c.title}</h2>
        <p className="ch-sub">{c.sub}</p>
      </header>
      <div className={c.layout ? `bento ${c.layout}` : "bento"}>
        {"notes" in b ? (
          <figure className="tile big notes-tile">
            <Notes />
            <figcaption>
              {b.label} <St end />
            </figcaption>
          </figure>
        ) : (
          <figure className="tile big">
            <figcaption>
              {b.label} <St end />
            </figcaption>
            <div className="screen">
              <Shot name={b.img} alt={b.alt} />
            </div>
          </figure>
        )}
        {c.tiles.map((t, n) => (
          <SmallTile key={n} t={t} c={c} />
        ))}
        <Window hour={c.hour} className="tile">
          {beat && <p className="label">{beat.title}</p>}
        </Window>
      </div>
    </section>
  );
}

function Night({ which }: { which: "full" | "short" }) {
  const n = HOME.phone.nights;
  const head = n[which];
  return (
    <figure className={`night ${which}`}>
      <figcaption>
        <b>{head.head}</b>
        <span>{head.slept}</span>
      </figcaption>
      <ol>
        {n.rows.map((r) => {
          const changed = which === "short" && r.short;
          const title = which === "short" && r.short ? r.short.title : r.title;
          const sub = which === "short" && r.short ? r.short.sub : r.sub;
          return (
            <li key={r.title} className="row" data-changed={changed ? "" : undefined} style={fill(r.k)}>
              <span className="t">
                {r.t}
                <span className="kw">{KIND[r.k].word}</span>
              </span>
              <span className="tx">
                <b>{title}</b>
                <span className="sub">{sub}</span>
              </span>
            </li>
          );
        })}
      </ol>
    </figure>
  );
}

/**
 * After the day: the part about your phone, on the night's paper whatever
 * the reader's phone is set to. Not a lazy-section: laid out as it came
 * near, it landed in one 50-80 ms frame mid-scroll at 4x CPU throttle (10
 * Dec 2026).
 */
function NightBand() {
  const p = HOME.phone;
  const y = HOME.yours;
  return (
    <section id="phone" className="night-band" aria-labelledby="phone-title">
      <div className="container">
        <header className="sec-head">
          <h2 id="phone-title" className="h-section">
            <Said parts={p.title} />
          </h2>
          <p className="lede">{p.sub}</p>
        </header>

        <div className="nights">
          <Night which="full" />
          <Night which="short" />
          <p className="cap">{p.nights.caption}</p>
        </div>

        <table className="ledger">
          <caption className="sr-only">What each signal reads, and what Saekhi does with it</caption>
          <thead>
            <tr>
              <th scope="col">Signal</th>
              <th scope="col">What it reads</th>
              <th scope="col">What Saekhi does</th>
            </tr>
          </thead>
          <tbody>
            {p.rows.map((r) => (
              <tr key={r.signal}>
                <th scope="row">
                  {r.signal}
                  <St state={stateOf(r.status)} end />
                </th>
                <td data-l="Reads">{r.reads}</td>
                <td data-l="Does">{r.does}</td>
              </tr>
            ))}
          </tbody>
        </table>
        <p className="not-read">{p.notRead}</p>
        <p className="fine">{p.fine}</p>

        <div className="yours">
          <figure className="tile big" style={fill("peach")}>
            <figcaption>
              {p.plateLabel} <St end />
            </figcaption>
            <div className="screen">
              <Shot name="privacy" w={760} h={1347} alt={p.plateAlt} dark />
            </div>
          </figure>
          <div>
            <h3 id="yours-title">
              <Said parts={y.title} />
            </h3>
            <p className="lede">{y.sub}</p>
            <ul className="promises" aria-labelledby="yours-title">
              {y.promises.map((x) => (
                <li key={x.title}>
                  <b>{x.title}</b>
                  <span>{x.body}</span>
                </li>
              ))}
            </ul>
          </div>
        </div>
      </div>
    </section>
  );
}

/** Everything it does, as a wall of tiles. Not lazy: two of its tiles are windows (Window.tsx). */
function Everything() {
  const w = HOME.wall;
  return (
    <section id="all" className="after everything" aria-labelledby="all-title">
      <div className="container">
        <header className="sec-head">
          <h2 id="all-title" className="h-section">
            {EVERYTHING_COUNT} {w.title}
          </h2>
          <p className="lede">{w.sub}</p>
        </header>
        <Wall />
      </div>
    </section>
  );
}

/** Whose day, as tabs (home.ts). Without the script all three panels show, one under another. */
function Who() {
  const w = HOME.who;
  return (
    <section id="who" className="after who lazy-section" style={{ containIntrinsicSize: "auto 1200px" }} aria-labelledby="who-title">
      <div className="container">
        <header className="sec-head">
          <h2 id="who-title" className="h-section">
            {w.title}
          </h2>
          <p className="lede">{w.body}</p>
        </header>
        <div className="tabs" role="tablist" aria-label="Whose day">
          {w.tabs.map((t, n) => (
            <button
              key={t.id}
              type="button"
              role="tab"
              id={`tab-${t.id}`}
              aria-controls={`panel-${t.id}`}
              aria-selected={n === 0}
              tabIndex={n === 0 ? 0 : -1}
            >
              {t.tab}
            </button>
          ))}
        </div>
        {w.tabs.map((t, n) => (
          <div
            key={t.id}
            className="panel"
            role="tabpanel"
            id={`panel-${t.id}`}
            aria-labelledby={`tab-${t.id}`}
            tabIndex={0}
            data-on={n === 0 ? "" : undefined}
          >
            <figure className="tile big" style={fill(t.fill)}>
              <figcaption>
                {t.label} <St state={stateOf(t.status)} end />
              </figcaption>
              <div className="screen">
                <Shot name={t.img} alt={t.alt} />
              </div>
            </figure>
            <div>
              <h3>{t.head}</h3>
              <ul className="ways">
                {t.lines.map((l) => (
                  <li key={l.text}>
                    {l.text}
                    {l.status !== "Works now" && (
                      <>
                        {" "}
                        <St state={stateOf(l.status)} />
                      </>
                    )}
                  </li>
                ))}
              </ul>
              <a className="more" href={t.link.href}>
                {t.link.label}
              </a>
            </div>
          </div>
        ))}
      </div>
    </section>
  );
}

function Faq() {
  const f = HOME.faq;
  return (
    <section id="faq" className="after faq lazy-section" style={{ containIntrinsicSize: "auto 620px" }} aria-labelledby="faq-title">
      <div className="container faq-grid">
        <div>
          <h2 id="faq-title" className="h-section">
            {f.title}
          </h2>
        </div>
        <div className="qs">
          {f.qs.map((x) => (
            <details key={x.q}>
              <summary>
                {x.q}
                <span className="plus" aria-hidden="true" />
              </summary>
              <p>{x.a}</p>
            </details>
          ))}
        </div>
      </div>
    </section>
  );
}

/** The waitlist as one row of today. Its box is ticked only when the list says yes (waitlist-form.js sets data-done on the form). */
function Join() {
  const j = HOME.join;
  return (
    <section id="join" className="join" aria-labelledby="join-title">
      <div className="container join-grid">
        <div>
          <h2 id="join-title">
            <Said parts={j.title} />
          </h2>
          <p>{j.sub}</p>
        </div>
        <form className="wl sheet" id="wl" action="/api/waitlist" method="post">
          <div className="th">
            <span className="dname">{j.head}</span>
          </div>
          <div className="row todo" style={fill("personal")}>
            <span className="t">{j.row.when}</span>
            <span className="tx">
              <span className="box" aria-hidden="true">
                <i>
                  <svg viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round">
                    <path d="M3.5 8.5l3 3 6-7" />
                  </svg>
                </i>
              </span>
              <span>
                <b>{j.row.title}</b>
                <span className="sub">{j.row.sub}</span>
              </span>
            </span>
          </div>
          <span className="hp" aria-hidden="true">
            <label>
              Leave this empty <input type="text" name="website" tabIndex={-1} autoComplete="off" />
            </label>
          </span>
          <div className="wl-row">
            <label className="sr-only" htmlFor="wlEmail">
              {j.label}
            </label>
            <input type="email" id="wlEmail" name="email" required placeholder={j.placeholder} autoComplete="email" />
            <button type="submit" className="btn">
              {j.button}
            </button>
          </div>
          <p className="note" aria-live="polite">
            {j.note}
          </p>
        </form>
      </div>
    </section>
  );
}

export default function Home() {
  return (
    <>
      <Nav links={NAV} cta={{ href: "#join", label: "Join the waitlist" }} current="/" stick={false} />
      <main id="main">
        <Strip />
        <Hero />
        <div className="chapters container">
          {CHAPTERS.map((c) => (
            <ChapterSection key={c.id} c={c} />
          ))}
        </div>
        <NightBand />
        <Everything />
        <Who />
        <Faq />
        <Join />
      </main>
      <Footer />
    </>
  );
}
