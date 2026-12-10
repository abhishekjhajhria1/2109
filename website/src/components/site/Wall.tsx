import type { CSSProperties } from "react";
import { BUILDING, COMING, EVERYTHING, HOME } from "@/content/home";
import { HORIZONS } from "@/content/horizons.gen";
import { fill } from "./Plate";
import { Window } from "./Window";
import { Status } from "@/components/ui/badge";

/**
 * Everything Saekhi does, as a wall of tiles (dec-site-mix): one tile per
 * group of EVERYTHING with every line in it, each on the fill of the chapter
 * it belongs to, then one plain tile for what we are building and what comes
 * next. On a wide screen the tiles flow in rows, each as wide as the words it
 * holds (--g, a share of a row): the groups that do most take the most room,
 * and the tiles in a row come out about as tall as each other. It is worked
 * out from the words, so it stays true when a line is added. Two small
 * groups are windows onto the lake at midday, their list on a paper label.
 *
 * On a phone the wall is one row that swipes sideways, a group at a time,
 * with the next tile showing at the edge (home.css): the 70 lines as a column
 * were about eight screens of a 27-screen page. The buttons under it and the
 * arrow keys move it a group at a time (startWall in src/entries/home.ts);
 * without a script it still swipes, and the buttons are not shown.
 *
 * At the foot of each fill tile, a horizon: three ridgelines drawn by the
 * same function as the scenery (scripts/scenery.mjs writes them to
 * horizons.gen.ts), in the tile's own deep tone, faint. Tokens only, so it
 * turns with light and dark, and nothing in it moves.
 */
const FILL: Record<string, string> = {
  plan: "sky",
  catch: "rose",
  remind: "peach",
  read: "butter",
  grow: "mint",
  remember: "peach",
  keep: "butter",
  life: "rose",
  yours: "mint",
};

/** The order on the wall: the two biggest first, the two windows side by side. */
const ORDER = ["plan", "catch", "read", "remind", "grow", "life", "yours", "remember", "keep"];
/** How much room a tile's words take, as a share of a row: its letters, a line's worth for each item, and the picture above a window's label. */
const ROW = 1900;
const share = (items: string[], win = false) => {
  const weight = items.reduce((n, x) => n + x.length + 25, 0) + (win ? 300 : 0);
  return { ["--g" as string]: ((weight / ROW) * 100).toFixed(1) } as CSSProperties;
};

function Horizon({ n }: { n: number }) {
  const h = HORIZONS[n % HORIZONS.length];
  return (
    <svg className="hz" viewBox="0 0 400 90" preserveAspectRatio="none" aria-hidden="true" focusable="false">
      {h.map((d, i) => (
        <path key={i} d={d} />
      ))}
    </svg>
  );
}

function Inside({ title, n, what, items }: { title: string; n: number; what: string; items: string[] }) {
  return (
    <>
      <div className="wt-head">
        <h3>{title}</h3>
        <span className="n">
          {n}
          <span className="sr-only"> things</span>
        </span>
      </div>
      <p className="what">{what}</p>
      <ul>
        {items.map((x) => (
          <li key={x}>{x}</li>
        ))}
      </ul>
    </>
  );
}

const Chevron = ({ back }: { back?: boolean }) => (
  <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true" focusable="false">
    <path d={back ? "M15 5l-7 7 7 7" : "M9 5l7 7-7 7"} fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
  </svg>
);

export function Wall() {
  const w = HOME.wall;
  const windows = w.windows;
  const count = EVERYTHING.length + 1;
  return (
    <>
      <div className="tiles" data-wall data-region={w.region}>
        {ORDER.map((id) => EVERYTHING.find((g) => g.id === id)!).map((g, n) => {
          const win = windows.includes(g.id);
          const style = { ...fill(FILL[g.id] ?? "mint"), ...share(g.items, win) };
          if (win)
            return (
              <Window key={g.id} hour="day" className="wt" style={style}>
                <div className="label">
                  <Inside title={g.title} n={g.items.length} what={g.what} items={g.items} />
                </div>
              </Window>
            );
          return (
            <div key={g.id} className="wt" style={style}>
              <Inside title={g.title} n={g.items.length} what={g.what} items={g.items} />
              <Horizon n={n} />
            </div>
          );
        })}
        <div className="wt later" style={share([...BUILDING, ...COMING])}>
          <h3>
            <Status state="building" />
          </h3>
          <ul>
            {BUILDING.map((x) => (
              <li key={x}>{x}</li>
            ))}
          </ul>
          <h3>
            <Status state="next" />
          </h3>
          <ul>
            {COMING.map((x) => (
              <li key={x}>{x}</li>
            ))}
          </ul>
        </div>
      </div>
      <div className="wall-nav">
        <p className="wall-count" data-wall-count data-of={w.of}>
          1 {w.of} {count}
        </p>
        <button type="button" className="wall-btn" data-wall-back aria-label={w.back}>
          <Chevron back />
        </button>
        <button type="button" className="wall-btn" data-wall-forward aria-label={w.forward}>
          <Chevron />
        </button>
      </div>
    </>
  );
}
