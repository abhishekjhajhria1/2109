import type { CSSProperties, ReactNode } from "react";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import {
  BooksDrawing,
  BubblesDrawing,
  CalendarDrawing,
  ChaiDrawing,
  ClockDrawing,
  LockDrawing,
  MoonDrawing,
  PathDrawing,
  PlaneDrawing,
  SunDrawing,
} from "@/components/site/Drawings";
import { EVERYTHING_COUNT, HOME } from "@/content/home";
import { ROADMAP_COUNT } from "@/content/work";

/**
 * saekhi.com's home page since 10 Dec 2026: the Pastel planner, drawn in code
 * so it is fast on an ordinary phone (the film it replaced, now on hold at
 * /film, drew 19 MB of frames). It says what Saekhi does in one screen: four
 * things that came in from four apps fall into one planned day.
 *
 * Prerendered by React and never hydrated. The page's script
 * (src/entries/home.ts) is plain: it plays the day once, runs the four small
 * things to tap, the tomorrow field and the waitlist. Without it every word
 * is here and the day is already planned.
 */

const NAV = [
  { href: "#how", label: "How it works" },
  { href: "#try", label: "Try it" },
  { href: "/guide", label: "Guide" },
  { href: "/work", label: "For work" },
];

/** The app's kind marks, drawn as the rows in Today draw them. */
const KIND: Record<string, ReactNode> = {
  class: <path d="M5 7h16v14H5z M9 7V4h8v3 M9 12h8 M9 16h5" />,
  study: <path d="M6 20l3-1 10-10-2-2L7 17zM15 7l2 2" />,
  exercise: <path d="M4 13h3M19 13h3M7 9v8M19 9v8M9.5 11v4M16.5 11v4M9.5 13h7" />,
  personal: <path d="M9 4h8v18H9z M12 19h2" />,
  deadline: (
    <>
      <circle cx="13" cy="13" r="8" />
      <path d="M13 9v4l3 2" />
    </>
  ),
};

function KindMark({ k }: { k: string }) {
  return (
    <svg className="ico" viewBox="0 0 26 26" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      {KIND[k]}
    </svg>
  );
}

const i = (n: number) => ({ ["--i" as string]: n }) as CSSProperties;

/** Two words of a headline, the second marked with the highlighter. */
function Said({ parts }: { parts: string[] }) {
  return (
    <>
      {parts[0]}
      <em>{parts[1]}</em>
    </>
  );
}

function Hero() {
  const h = HOME.hero;
  return (
    <section className="hero" aria-labelledby="hero-title">
      <div className="container hero-grid">
        <div className="copy">
          <h1 id="hero-title" className="enter">
            <Said parts={h.title} />
          </h1>
          <p className="lede enter" style={i(1)}>
            {h.lede}
          </p>
          <div className="acts enter" style={i(2)}>
            <a className="btn" href="#join">
              {h.join}
            </a>
            <a className="btn line" href="#try">
              {h.tryIt}
            </a>
          </div>
          <p className="small enter" style={i(3)}>
            {h.small}
          </p>
          <PathDrawing className="trail" />
        </div>

        <div className="stage" id="stage">
          <SunDrawing className="sun" />
          <ul className="pile" aria-label="What came in">
            {h.pile.map((r) => (
              <li key={r.src} className="raw caught" data-kind={r.kind} style={{ ["--rot" as string]: `${r.rot}deg` }}>
                <span className="src">{r.src}</span>
                {r.kind === "chat" && (
                  <>
                    <b>{r.who}</b> {r.body}
                  </>
                )}
                {r.kind === "video" && (
                  <>
                    <span className="play" aria-hidden="true" />
                    {r.body}
                  </>
                )}
                {r.kind === "voice" && (
                  <>
                    {r.body}
                    <span className="wave" aria-hidden="true">
                      {[6, 11, 8, 14, 5, 10, 13, 7, 9, 12, 6, 10, 4].map((n, j) => (
                        <i key={j} style={{ height: n }} />
                      ))}
                    </span>
                  </>
                )}
                {r.kind === "shot" && <span className="notice">{r.body}</span>}
                <span className="tag">{h.caught}</span>
              </li>
            ))}
          </ul>

          <div className="today">
            <div className="th">
              <span className="dname">{h.day}</span>
              <span className="pill bg-pastel-butter">{h.chip}</span>
              <span className="by">{h.by}</span>
            </div>
            <ol className="rows" aria-label={`${h.day}, ${h.by.toLowerCase()}`}>
              {h.rows.map((r) => (
                <li key={r.title} className="row" data-k={r.k} data-from={r.from ?? ""}>
                  <KindMark k={r.k} />
                  <span className="t">
                    {r.t}
                    {r.a && <small>{r.a}</small>}
                  </span>
                  <span className="tx">
                    <b>{r.title}</b>
                    <span className="sub">{r.sub}</span>
                  </span>
                </li>
              ))}
            </ol>
            <button type="button" className="replay" data-replay="" hidden>
              <svg viewBox="0 0 20 20" aria-hidden="true" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                <path d="M4 10a6 6 0 1 0 2-4.5" />
                <path d="M4 3v3.5h3.5" />
              </svg>
              {h.replay}
            </button>
          </div>
        </div>
      </div>
    </section>
  );
}

function How() {
  const h = HOME.how;
  const [catches, plans, keeps, best] = h.verbs;
  const art = [BubblesDrawing, CalendarDrawing, ClockDrawing, BooksDrawing];
  const fills = ["bg-pastel-sky", "bg-pastel-butter", "bg-pastel-peach", "bg-pastel-mint"];
  const tiles = [
    <div key="share" className="tile" data-tile="share">
      <span className="k">{catches.tile.label}</span>
      <span className="share">
        <i aria-hidden="true" />
        <i aria-hidden="true" />
        <i aria-hidden="true" />
        <button type="button" className="chip" data-act="" aria-pressed="false">
          {catches.tile.button}
        </button>
      </span>
      <p className="out" aria-live="polite">
        {catches.tile.result}
      </p>
    </div>,
    <div key="ring" className="tile" data-tile="ring">
      <span className="k">{plans.tile.label}</span>
      <b className="it">{plans.tile.item}</b>
      <span className="mb">
        <button type="button" className="chip" data-act="done">
          {plans.tile.done}
        </button>
        <button type="button" className="chip" data-act="later">
          {plans.tile.later}
        </button>
      </span>
      <p className="out" aria-live="polite" data-done={plans.tile.wasDone} data-later={plans.tile.wasLater}>
        {plans.tile.wasLater}
      </p>
    </div>,
    <div key="fit" className="tile" data-tile="fit">
      <ul className="fit">
        {(keeps.tile.items ?? []).map((x) => (
          <li key={x.title}>
            <span className="it">{x.title}</span> <span className="k" data-now={x.now}>&middot; {x.was}</span>
          </li>
        ))}
      </ul>
      <span className="mb">
        <button type="button" className="chip" data-act="" aria-pressed="false">
          {keeps.tile.button}
        </button>
      </span>
    </div>,
    <div key="recall" className="tile" data-tile="recall">
      <span className="k">{best.tile.label}</span>
      <b>{best.tile.question}</b>
      <p className="out" aria-live="polite">
        {best.tile.answer}
      </p>
      <span className="mb">
        <button type="button" className="chip" data-act="" data-next={best.tile.next} aria-pressed="false">
          {best.tile.button}
        </button>
      </span>
    </div>,
  ];
  return (
    <section id="how" className="after how lazy-section" style={{ containIntrinsicSize: "auto 1100px" }} aria-labelledby="how-title">
      <div className="container">
        <p className="kick">{h.kick}</p>
        <h2 id="how-title" className="h-section">
          <Said parts={h.title} />
        </h2>
        <p className="lede">{h.sub}</p>
        <div className="verbs">
          {h.verbs.map((v, n) => {
            const Art = art[n];
            return (
              <article key={v.title} className={`verb ${fills[n]}`}>
                <Art className="verb-art" />
                <h3>{v.title}</h3>
                <p>{v.body}</p>
                {tiles[n]}
              </article>
            );
          })}
        </div>
      </div>
    </section>
  );
}

function Tomorrow() {
  const t = HOME.tomorrow;
  return (
    <section id="try" className="after tomorrow lazy-section" style={{ containIntrinsicSize: "auto 760px" }} aria-labelledby="try-title">
      <div className="container try-grid">
        <div>
          <p className="kick">{t.kick}</p>
          <h2 id="try-title" className="h-section">
            <Said parts={t.title} />
          </h2>
          <p className="lede">{t.sub}</p>
          <form className="field" autoComplete="off">
            <label className="sr-only" htmlFor="tmIn">
              {t.label}
            </label>
            <input id="tmIn" type="text" enterKeyHint="done" placeholder={t.placeholder} maxLength={140} spellCheck={false} />
          </form>
          <p className="hint">
            {t.or}{" "}
            {t.tries.map((x, n) => (
              <span key={x}>
                {n > 0 && " or "}
                <button type="button" data-try={x}>
                  {x}
                </button>
              </span>
            ))}
          </p>
          <p className="small">{t.small}</p>
        </div>
        <div className="tm-day">
          <div className="th">
            <span className="dname">{t.head}</span>
            <MoonDrawing className="moon" />
          </div>
          <ol className="day" aria-label={t.listLabel} />
          <p className="empty">{t.empty}</p>
          <p className="status" aria-live="polite" />
        </div>
      </div>
    </section>
  );
}

function Who() {
  const w = HOME.who;
  return (
    <section id="who" className="after who lazy-section" style={{ containIntrinsicSize: "auto 640px" }} aria-labelledby="who-title">
      <div className="container who-grid">
        <div>
          <p className="kick">{w.kick}</p>
          <h2 id="who-title" className="h-section">
            <Said parts={w.title} />
          </h2>
          <p className="lede">{w.body}</p>
        </div>
        <div className="who-cards">
          <ChaiDrawing className="chai" />
          <a className="go bg-pastel-sky" href="/guide">
            <b className="num">{EVERYTHING_COUNT}</b>
            <span>{w.guide.count}</span>
            <span className="to">
              {w.guide.label} <span aria-hidden="true">&rarr;</span>
            </span>
          </a>
          <a className="go bg-pastel-peach" href="/work">
            <b className="num">{ROADMAP_COUNT}</b>
            <span>{w.work.count}</span>
            <span className="to">
              {w.work.label} <span aria-hidden="true">&rarr;</span>
            </span>
          </a>
        </div>
      </div>
    </section>
  );
}

function Yours() {
  const y = HOME.yours;
  return (
    <section id="yours" className="after yours lazy-section" style={{ containIntrinsicSize: "auto 760px" }} aria-labelledby="yours-title">
      <div className="container">
        <div className="yours-head">
          <div>
            <p className="kick">{y.kick}</p>
            <h2 id="yours-title" className="h-section">
              <Said parts={y.title} />
            </h2>
            <p className="lede">{y.sub}</p>
          </div>
          <LockDrawing className="lock" />
        </div>
        <ul className="promises">
          {y.promises.map((p) => (
            <li key={p.title} className="card">
              <span className="tick" aria-hidden="true">
                <svg viewBox="0 0 12 12" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
                  <path d="M2.5 6.2l2.3 2.3 4.7-5" />
                </svg>
              </span>
              <b>{p.title}</b>
              <span>{p.body}</span>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}

function Faq() {
  const f = HOME.faq;
  return (
    <section id="faq" className="after faq lazy-section" style={{ containIntrinsicSize: "auto 720px" }} aria-labelledby="faq-title">
      <div className="container faq-grid">
        <div>
          <p className="kick">{f.kick}</p>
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
        <div className="join-form">
          <PlaneDrawing className="plane" />
          <form className="wl" id="wl" action="/api/waitlist" method="post">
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
      </div>
    </section>
  );
}

export default function Home() {
  return (
    <>
      <Nav links={NAV} cta={{ href: "#join", label: "Join the waitlist" }} current="/" />
      <main id="main">
        <Hero />
        <How />
        <Tomorrow />
        <Who />
        <Yours />
        <Faq />
        <Join />
      </main>
      <Footer />
    </>
  );
}
