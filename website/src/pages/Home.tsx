import type { CSSProperties } from "react";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import { EVERYTHING_COUNT, HOME } from "@/content/home";
import { ROADMAP_COUNT } from "@/content/work";

/**
 * saekhi.com's home page since 10 Dec 2026, in the app's own paper
 * (dec-site-plates): warm white, ink, and the app's five muted fills. The
 * owner wanted a mature pastel, "an art piece", with the app's screens in it,
 * so the real screens hang as prints (.plate), each on its kind's colour with
 * a wall label saying what Saekhi did and whether it works now.
 *
 * Prerendered by React and never hydrated. The page's script
 * (src/entries/home.ts) is plain: it plays the day once, runs the tomorrow
 * field and the waitlist. Without it every word is here and the day is
 * already planned.
 */

const NAV = [
  { href: "#try", label: "Try it" },
  { href: "#how", label: "What it does" },
  { href: "#phone", label: "On your phone" },
  { href: "/guide", label: "Guide" },
];

/** Each kind of thing in a day: its fill (index.css) and the word beside it. */
const KIND: Record<string, { fill: string; word: string }> = {
  class: { fill: "sky", word: "Class" },
  study: { fill: "mint", word: "Study" },
  exercise: { fill: "peach", word: "Exercise" },
  personal: { fill: "butter", word: "Personal" },
  deadline: { fill: "rose", word: "Deadline" },
};

/** The field the hero hangs on: a sample day from 7 am to 11 pm painted as
 *  bands, each kind's fill as tall as its hours, the wall left bare where the
 *  day is free. No words: it is the day as a picture (.dayfield in home.css). */
const FIELD: [string, number][] = [
  ["peach", 1],
  ["", 0.6],
  ["sky", 2],
  ["butter", 0.5],
  ["", 1.2],
  ["mint", 2],
  ["", 0.5],
  ["rose", 1],
  ["butter", 0.7],
  ["mint", 1.2],
  ["", 0.8],
  ["butter", 0.6],
];

const i = (n: number) => ({ ["--i" as string]: n }) as CSSProperties;
/** A kind's fill and its deep partner, for a row or a plate's mat. */
const fill = (k: string) => {
  const f = KIND[k]?.fill ?? k;
  return { ["--f" as string]: `var(--${f})`, ["--fi" as string]: `var(--${f}-ink)` } as CSSProperties;
};

/** A headline in two parts, said as one sentence. */
function Said({ parts }: { parts: string[] }) {
  return (
    <>
      {parts[0]}
      <em>{parts[1]}</em>
    </>
  );
}

/** Works now / Building now, at the end of a label (positioning: never "Coming"). */
function Status({ s }: { s: string }) {
  return (
    <span className="st" data-s={s === "Works now" ? "now" : "building"}>
      {s}.
    </span>
  );
}

/** One of the app's screens, light or dark as the reader's phone is. */
function Shot({ name, w, h, alt }: { name: string; w: number; h: number; alt: string }) {
  const src = `/assets/plates/${name}`;
  return (
    <picture>
      <source media="(prefers-color-scheme: dark)" srcSet={`${src}-dark.webp`} />
      <img src={`${src}-light.webp`} alt={alt} width={w} height={h} decoding="async" loading="lazy" />
    </picture>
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
          <ul className="proof enter" style={i(3)}>
            {h.proof.map((p) => (
              <li key={p}>{p}</li>
            ))}
          </ul>
        </div>

        <div className="stage" id="stage">
          <div className="dayfield" aria-hidden="true">
            {FIELD.map(([f, w], n) => (
              <i key={n} style={{ ["--f" as string]: f ? `var(--${f})` : "var(--background)", flexGrow: w }} />
            ))}
          </div>
          <ul className="pile" aria-label="What came in">
            {h.pile.map((r) => (
              <li key={r.src} className="raw caught" data-kind={r.kind} style={{ ["--rot" as string]: `${r.rot * 0.5}deg` }}>
                <span className="src">{r.src}</span>
                {r.kind === "chat" && (
                  <span className="body">
                    <b>{r.who}</b> {r.body}
                  </span>
                )}
                {r.kind === "video" && (
                  <span className="body">
                    <span className="play" aria-hidden="true" />
                    {r.body}
                  </span>
                )}
                {r.kind === "voice" && (
                  <span className="body">
                    {r.body}
                    <span className="wave" aria-hidden="true">
                      {[6, 11, 8, 14, 5, 10, 13, 7, 9, 12, 6, 10, 4].map((n, j) => (
                        <i key={j} style={{ height: n }} />
                      ))}
                    </span>
                  </span>
                )}
                {r.kind === "shot" && <span className="body notice">{r.body}</span>}
                <span className="tag">{h.caught}</span>
              </li>
            ))}
          </ul>

          <div className="today">
            <div className="th">
              <span className="dname">{h.day}</span>
              <span className="by">{h.by}</span>
            </div>
            <ol className="rows" aria-label={`${h.day}, ${h.by.toLowerCase()}`}>
              {h.rows.map((r) => (
                <li key={r.title} className="row" data-from={r.from ?? ""} style={fill(r.k)}>
                  <span className="t">
                    {r.t}
                    {r.a && <small>{r.a}</small>}
                    <span className="kw">{KIND[r.k].word}</span>
                  </span>
                  <span className="tx">
                    <b>{r.title}</b>
                    <span className="sub">{r.sub}</span>
                  </span>
                </li>
              ))}
            </ol>
            <button type="button" className="replay" data-replay="" hidden>
              <svg viewBox="0 0 20 20" aria-hidden="true" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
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

function Plates() {
  const p = HOME.plates;
  return (
    <section id="how" className="after plates lazy-section" style={{ containIntrinsicSize: "auto 2600px" }} aria-labelledby="how-title">
      <div className="container">
        <header className="sec-head">
          <h2 id="how-title" className="h-section">
            <Said parts={p.title} />
          </h2>
          <p className="lede">{p.sub}</p>
        </header>
        <div className="wall">
          {p.items.map((x) => (
            <figure key={x.img} className="plate" style={fill(x.fill)}>
              <div className="mat">
                <Shot name={x.img} w={x.w} h={x.h} alt={x.alt} />
              </div>
              <figcaption>
                <h3>{x.verb}</h3>
                <p>
                  {x.label} <Status s={x.status} />
                </p>
              </figcaption>
            </figure>
          ))}
        </div>
      </div>
    </section>
  );
}

function Small() {
  const s = HOME.small;
  return (
    <section id="small" className="after small lazy-section" style={{ containIntrinsicSize: "auto 1300px" }} aria-labelledby="small-title">
      <div className="container">
        <header className="sec-head">
          <h2 id="small-title" className="h-section">
            <Said parts={s.title} />
          </h2>
          <p className="lede">{s.sub}</p>
        </header>
        <dl className="qa">
          {s.items.map((x) => (
            <div key={x.q}>
              <dt>{x.q}</dt>
              <dd>
                {x.a} <Status s={x.status} />
              </dd>
            </div>
          ))}
        </dl>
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

function OnYourPhone() {
  const p = HOME.phone;
  const y = HOME.yours;
  return (
    <section id="phone" className="after phone-sec lazy-section" style={{ containIntrinsicSize: "auto 2800px" }} aria-labelledby="phone-title">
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

        <table className="signals">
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
                  <Status s={r.status} />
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
          <figure className="plate" style={fill("peach")}>
            <div className="mat">
              <Shot name="privacy" w={760} h={1347} alt={p.plateAlt} />
            </div>
            <figcaption>
              <p>
                {p.plateLabel} <Status s="Works now" />
              </p>
            </figcaption>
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

function Tomorrow() {
  const t = HOME.tomorrow;
  return (
    <section id="try" className="after tomorrow lazy-section" style={{ containIntrinsicSize: "auto 760px" }} aria-labelledby="try-title">
      <div className="container try-grid">
        <div>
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
          <h2 id="who-title" className="h-section">
            <Said parts={w.title} />
          </h2>
          <p className="lede">{w.body}</p>
        </div>
        <div className="who-cards">
          <a className="go" href="/guide" style={fill("sky")}>
            <b className="num">{EVERYTHING_COUNT}</b>
            <span>{w.guide.count}</span>
            <span className="to">
              {w.guide.label} <span aria-hidden="true">&rarr;</span>
            </span>
          </a>
          <a className="go" href="/work" style={fill("peach")}>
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

function Faq() {
  const f = HOME.faq;
  return (
    <section id="faq" className="after faq lazy-section" style={{ containIntrinsicSize: "auto 720px" }} aria-labelledby="faq-title">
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
    </section>
  );
}

export default function Home() {
  return (
    <>
      <Nav links={NAV} cta={{ href: "#join", label: "Join the waitlist" }} current="/" />
      <main id="main">
        <Hero />
        <Tomorrow />
        <Plates />
        <Small />
        <OnYourPhone />
        <Who />
        <Faq />
        <Join />
      </main>
      <Footer />
    </>
  );
}
