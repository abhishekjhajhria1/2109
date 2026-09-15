// When "tonight", "tomorrow" and "the weekend" actually are.
//
// A reminder is set for a wall-clock instant, and the core holds no clock and
// knows nobody's timezone (I-4). So the surface answers this, and it answers it
// with real instants rather than offsets, because the control that offers them
// has to say exactly what it sets (ADR-0044).
//
// Pure, and `now` is a parameter, so the awkward cases - late at night, on a
// Saturday, across a month or a year boundary - are testable rather than
// hopeful. See `test/when.cjs`.

/**
 * When "tonight" and the rest actually are, for this reader, right now.
 *
 * Computed here rather than in the core, which holds no clock and does not know
 * anybody's timezone (I-4). Each one returns a real instant so the control can
 * say the time it is about to set - ADR-0044: every control says what it sets.
 *
 * Anything already past rolls to the next day. Offering somebody "tonight, 8pm"
 * at nine in the evening is offering them a reminder that fires immediately.
 */
export function whenChoices(now = new Date()) {
  const at = (days, hour) => {
    const when = new Date(now);
    when.setDate(when.getDate() + days);
    when.setHours(hour, 0, 0, 0);
    return when;
  };

  const tonight = now.getHours() < 20 ? at(0, 20) : at(1, 20);
  const tomorrow = at(1, 9);

  // The coming Saturday. Today, if today is Saturday and the hour has not gone.
  const toSaturday = (6 - now.getDay() + 7) % 7;
  const weekend = at(toSaturday === 0 && now.getHours() >= 10 ? 7 : toSaturday, 10);

  const clock = (date) =>
    date.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
  const day = (date) => date.toLocaleDateString([], { weekday: "long" });

  return [
    { label: "Tonight", when: tonight, says: `${day(tonight)} at ${clock(tonight)}` },
    { label: "Tomorrow", when: tomorrow, says: `${day(tomorrow)} at ${clock(tomorrow)}` },
    { label: "Weekend", when: weekend, says: `${day(weekend)} at ${clock(weekend)}` },
  ];
}

/** Builds an `<svg>` from a shape list. */
function svgOf(shapes, viewBox = "0 0 24 24") {
  const svg = document.createElementNS(SVG_NS, "svg");
  svg.setAttribute("viewBox", viewBox);
  svg.setAttribute("aria-hidden", "true");
  for (const [tag, attrs] of shapes) {
    const shape = document.createElementNS(SVG_NS, tag);
    for (const [name, value] of Object.entries(attrs)) shape.setAttribute(name, value);
    svg.appendChild(shape);
  }
  return svg;
}

/** Which glyph a saved thing gets, by what kind of thing it is. */
const KIND_GLYPHS = {
  article: "article",
  video: "video",
  pdf: "pdf",
  selection: "selection",
  bookmark: "bookmark",
};

/**
 * The leading tile: a saturated rounded square carrying the temperature.
 *
 * The glyph is punched out in the ground colour, which is near-white on the
 * chart and near-black in the sky — so one rule keeps it legible in both
 * themes without a second set of tokens.
 */
function tile(state, glyph) {
  const el = document.createElement("span");
  el.className = "tile";
  if (state) el.dataset.state = state;
  el.appendChild(svgOf(GLYPHS[glyph] ?? GLYPHS.concept));
  return el;
}

/** The chevron that says a row goes somewhere. Actionable rows only. */
function chevron() {
  const el = document.createElement("span");
  el.className = "chev";
  el.appendChild(svgOf(GLYPHS.chevron, "0 0 8 14"));
  return el;
}

function pip(state) {
  const el = document.createElement("span");
  el.className = "pip";
  if (state) el.dataset.state = state;
  return el;
}

function row({ state, glyph, title, sub, count, onClick }) {
  const el = document.createElement(onClick ? "button" : "div");
  el.className = "row";
  if (onClick) {
    el.type = "button";
    el.addEventListener("click", onClick);
  }

  const main = document.createElement("div");
  main.className = "row-main";

  const heading = document.createElement("div");
  heading.className = "row-t";
  heading.textContent = title;
  main.appendChild(heading);

  if (sub) {
    const detail = document.createElement("div");
    detail.className = "row-s";
    detail.textContent = sub;
    main.appendChild(detail);
  }

  el.append(tile(state, glyph), main);

  if (count !== undefined) {
    const tally = document.createElement("span");
    tally.className = "row-n";
    tally.textContent = count;
    el.appendChild(tally);
  }

  if (onClick) el.appendChild(chevron());

  return el;
}

/** "4h 20m" reads better than "260 min" once a backlog gets real. */
function formatMinutes(total) {
  if (total < 60) return `${total}m`;
  const hours = Math.floor(total / 60);
  const minutes = total % 60;
  return minutes === 0 ? `${hours}h` : `${hours}h ${minutes}m`;
}

// ---- Today ----

/**
 * One sentence naming the state of things.
 *
 * Ordered by what deserves attention, not by what is largest: work that is due
 * beats knowledge that is slipping, which beats reading that is waiting. Only
 * one of them is ever said, because a headline that lists everything is a list.
 */
function headline(today) {
  const el = $("headline");
  el.replaceChildren();

  const say = (strong, rest) => {
    const em = document.createElement("em");
    em.textContent = strong;
    el.append(em, document.createTextNode(rest));
  };

  if (today.due_cards > 0) {
    say(plural(today.due_cards, "card", "cards"), ` ready to review — about ${today.due_minutes} minutes.`);
  } else if (today.slipping > 0) {
    say(plural(today.slipping, "concept", "concepts"), " starting to slip.");
  } else if (today.inbox_count > 0) {
    const time = today.inbox_minutes > 0 ? ` — ${formatMinutes(today.inbox_minutes)} of reading.` : ".";
    say(plural(today.inbox_count, "thing", "things"), ` waiting${time}`);
  } else if (today.concepts_known > 0) {
    say(plural(today.concepts_known, "concept", "concepts"), " holding steady. Nothing due.");
  } else {
    el.textContent = "Nothing here yet. Save something worth keeping.";
  }
}

/**
 * The census bar: the whole syllabus as one line of temperature.
 *
 * Width is proportion and colour is state, so "how much do I know" is one
 * glance rather than a number to interpret. Unlit is included deliberately —
 * a bar that only showed progress would hide how far there is to go.
 */
function census(counts) {
  const total = Object.values(counts).reduce((sum, n) => sum + n, 0);
  $("census-group").hidden = total === 0;
  if (total === 0) return;

  const bar = $("census-bar");
  const legend = $("census-legend");
  bar.replaceChildren();
  legend.replaceChildren();

  for (const state of TEMPERATURES) {
    const n = counts[state] ?? 0;
    if (n === 0) continue;

    const segment = document.createElement("div");
    segment.className = "census-seg";
    segment.dataset.state = state;
    segment.style.flexGrow = String(n);
    segment.title = `${n} ${TEMPERATURE_WORDS[state]}`;
    bar.appendChild(segment);

    const item = document.createElement("li");
    const value = document.createElement("b");
    value.textContent = n;
    item.append(pip(state), value, document.createTextNode(` ${TEMPERATURE_WORDS[state]}`));
    legend.appendChild(item);
  }
}

function renderToday(today) {
  headline(today);
  census(today.census ?? {});

  const rows = $("today-rows");
  rows.classList.remove("skeleton");
  rows.replaceChildren();

  if (today.due_cards > 0) {
    rows.appendChild(row({
      state: today.slipping > 0 ? "cooling" : "encoded",
      glyph: "review",
      title: "Due for review",
      sub: `about ${today.due_minutes} min`,
      count: today.due_cards,
      onClick: startReview,
    }));
  }

  if (today.slipping > 0) {
    rows.appendChild(row({
      state: "cooling",
      glyph: "slipping",
      title: "Slipping away",
      sub: "recall below target",
      count: today.slipping,
    }));
  }

  if (today.inbox_count > 0) {
    rows.appendChild(row({
      state: "seen",
      glyph: "saved",
      title: "Saved, unread",
      sub: today.inbox_minutes > 0 ? `${formatMinutes(today.inbox_minutes)} of reading` : "length unknown",
      count: today.inbox_count,
      onClick: () => selectPane("library"),
    }));
  }

  if (rows.childElementCount === 0) {
    rows.appendChild(row({
      title: "Nothing waiting",
      sub: "you are caught up",
    }));
  }

  const next = today.next_to_learn ?? [];
  $("next-group").hidden = next.length === 0;
  if (next.length > 0) {
    const list = $("next-rows");
    list.replaceChildren();
    for (const concept of next.slice(0, 3)) {
      list.appendChild(row({
        state: "unlit",
        glyph: "concept",
        title: conceptName(concept),
        onClick: () => openWorkings(concept),
      }));
    }
  }

  const offer = $("offer");
  const copy = today.offer && OFFERS[today.offer];
  offer.hidden = !copy;
  if (copy) {
    offer.replaceChildren();
    const title = document.createElement("strong");
    title.textContent = copy[0];
    offer.append(title, document.createTextNode(copy[1]));
  }
}

/**
 * Concept ids are namespaced slugs (`quant/arithmetic/ratio-proportion`).
 * The last segment is the name; the rest is filing, and filing is not a label.
 */
function conceptName(id) {
  const leaf = id.split("/").pop() ?? id;
  return leaf.replace(/-/g, " ").replace(/^./, (c) => c.toUpperCase());
}

// ---- Library ----

/**
 * A trailing control on an inbox row.
 *
 * Always visible rather than revealed on hover: hover-only controls are
 * undiscoverable, and on a 372px surface there is no room to be coy about the
 * two things you actually do with an inbox.
 */
function triageButton({ glyph, label, onClick }) {
  const button = document.createElement("button");
  button.type = "button";
  button.className = "triage";
  button.title = label;
  button.setAttribute("aria-label", label);
  button.appendChild(svgOf(GLYPHS[glyph]));
  button.addEventListener("click", (event) => {
    // The row underneath opens the link; this must not do both.
    event.stopPropagation();
    onClick();
  });
  return button;
}
