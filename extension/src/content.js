// Runs in the page. Extracts, and shows the one piece of UI that lives outside
// the popup: a small confirmation after a save.
//
// This script never touches storage and never decides anything. It reads the
// page, hands what it found to the service worker, and reports back.
//
// Nothing here fires on its own. Every capture starts with a keystroke, a
// context menu, or a click on the selection button - see DECISIONS.md on the
// capture posture. If you add an automatic trigger to this file, you are
// changing a promise made to users, not adding a feature.

const TOAST_ID = "__constellation_toast";
const BUTTON_ID = "__constellation_selection_button";
const PILL_ID = "__constellation_pill";

/** Loaded lazily so the extractor's cost is paid only by pages that get saved. */
async function extractor() {
  return import(chrome.runtime.getURL("src/lib/extract.js"));
}

/**
 * When "tonight" and the rest are, loaded the same way and for the same reason.
 *
 * The core holds no clock and knows nobody's timezone (I-4), so the instant a
 * reminder names is a question only a surface can answer - and this is the
 * surface standing on the page the reader is looking at.
 */
async function calendar() {
  return import(chrome.runtime.getURL("src/lib/when.js"));
}

function ask(message) {
  return chrome.runtime.sendMessage(message);
}

// ---- the page furniture ----
//
// Two pieces of interface live outside the popup: a bubble next to a selection
// and a confirmation after a save. Both are built with inline styles rather
// than a stylesheet, deliberately - a content script cannot trust the page's
// CSS, and a page that happens to define `.row` must not be able to restyle
// our controls. Everything here therefore repeats the token values from
// popup.css by hand. If you change a colour there, change it here too; there
// is no way to share them without shipping a stylesheet into every page.

const DARK = () => window.matchMedia("(prefers-color-scheme: dark)").matches;

/** The token set, twice, because the page cannot give us custom properties. */
/**
 * Whether the reader has asked their system for less movement.
 *
 * Read at each use rather than once at load. A content script outlives the
 * setting by hours, and somebody who turns Reduce Motion on should not have to
 * reload every open tab before anything obeys them.
 */
function stillness() {
  return window.matchMedia?.("(prefers-reduced-motion: reduce)").matches === true;
}

/**
 * A focus ring for a button drawn with inline styles.
 *
 * Both buttons here are `border: 0; background: transparent`, so a keyboard
 * user who tabs onto one has no idea where they are. A stylesheet would say
 * `:focus-visible`; a content script cannot ship one into the page, so the
 * pseudo-class is asked for directly. It is the pseudo-class rather than plain
 * focus because a ring after a mouse click is noise - the same distinction
 * popup.css makes with its fifteen `:focus-visible` rules.
 */
function ringed(button, colour) {
  const ring = (on) => {
    button.style.outline = on ? `2px solid ${colour}` : "none";
    button.style.outlineOffset = on ? "2px" : "0";
  };
  button.addEventListener("focus", () => ring(button.matches(":focus-visible")));
  button.addEventListener("blur", () => ring(false));
}

function skin() {
  return DARK()
    ? {
        // Graphite on black (ADR-0054), repeating popup.css by hand.
        glass: "rgba(22,23,26,0.86)",
        edge: "rgba(255,255,255,0.10)",
        ink: "#ecedef",
        soft: "#9b9da4",
        faint: "#6c6e76",
        lift: "0 10px 34px rgba(0,0,0,0.62)",
        seen: "#d27a57",
        cooling: "#b27394",
        mastered: "#7ee8d2",
        ground: "#050506",
      }
    : {
        // Graphite on paper.
        glass: "rgba(255,255,255,0.88)",
        edge: "rgba(17,18,20,0.10)",
        ink: "#111214",
        soft: "#54565c",
        faint: "#85878e",
        lift: "0 10px 30px rgba(17,18,20,0.18)",
        seen: "#a8502f",
        cooling: "#874566",
        mastered: "#0f7a66",
        ground: "#f0f1f2",
      };
}

const SANS = "system-ui, -apple-system, 'Segoe UI', sans-serif";
const MONO = "ui-monospace, 'Cascadia Mono', 'SF Mono', Menlo, Consolas, monospace";

/** A rounded tile with a glyph punched out, matching the popup's rows. */
function tileEl(colour, path, tone) {
  const tile = document.createElement("span");
  Object.assign(tile.style, {
    width: "28px",
    height: "28px",
    borderRadius: "8px",
    flex: "none",
    display: "grid",
    placeItems: "center",
    background: colour,
  });
  tile.innerHTML =
    `<svg viewBox="0 0 24 24" style="width:16px;height:16px;display:block;fill:none;` +
    `stroke:${tone};stroke-width:2;stroke-linecap:round;stroke-linejoin:round">${path}</svg>`;
  return tile;
}

const GLYPH = {
  saved: '<path d="M6.5 4.5h11v15l-5.5-4-5.5 4z"/>',
  selection: '<path d="M6 8h12"/><path d="M6 12h12"/><path d="M6 16h7"/>',
  warn: '<path d="M12 7v6"/><circle cx="12" cy="16.6" r="1"/>',
  video: '<path d="M4.5 6.5h15v11h-15z"/><path d="M10.5 10l4 2-4 2z"/>',
  later: '<circle cx="12" cy="12" r="7.5"/><path d="M12 8.2V12l2.6 1.6"/>',
};

// ---- what a capture actually costs ----

/**
 * How long a thing runs, said the way a person says it.
 *
 * `90 sec` rather than `1 min 30 sec`, and `1h 12m` rather than `72 min`,
 * because the unit a number is given in is itself a claim about the size of
 * the thing.
 */
function runtime(seconds) {
  if (seconds < 90) return `${seconds} sec`;
  const minutes = Math.round(seconds / 60);
  if (minutes < 60) return `${minutes} min`;
  const hours = Math.floor(minutes / 60);
  const rest = minutes % 60;
  return rest === 0 ? `${hours}h` : `${hours}h ${rest}m`;
}

/**
 * One sentence about what was just kept, in that thing's own units.
 *
 * **A video is not measured in words.** `extract` reads the real runtime off
 * the page and the op carries it (ADR-0066) - and until this function existed
 * the confirmation threw it away and described a forty-five minute lecture as
 * "about 6 min to read", because the words on a video page are its description
 * and its channel name. The capture was filed correctly and then described
 * wrongly one line later, which is exactly the class of defect no test fails
 * and every reader notices.
 */
function describe(extracted, minutes = null) {
  switch (extracted.kind) {
    case "video":
      return extracted.seconds
        ? `Saved - ${runtime(extracted.seconds)} to watch`
        : "Saved to watch later";
    case "selection":
      return `${extracted.words} words from ${extracted.title || "this page"}`;
    case "bookmark":
      return "Kept as a bookmark - not much readable text here";
    case "pdf":
      return "Saved - a PDF, kept whole";
    default:
      // The core's reading time, carried back on the save's reply. This page
      // used to divide the word count by 220 itself - a second answer to a
      // question the core answers for the library - so the toast and the
      // library could have disagreed about the same page.
      return minutes ? `Saved - about ${minutes} min to read` : "Saved to read later";
  }
}

/** Which glyph a kept thing gets, by what kind of thing it is. */
function glyphFor(kind) {
  if (kind === "video") return "video";
  if (kind === "selection") return "selection";
  return "saved";
}

/**
 * The floating glass panel, which two things now sit in.
 *
 * Factored out when the when-chooser arrived rather than copied, because the
 * container carries the one motion rule this file has to get right: **Reduced
 * Motion loses the travel and nothing else.** The panel still appears, still
 * says the same thing, and still holds for as long. Making it *faster* would
 * be the wrong answer - there would be movement, just movement nobody asked
 * for at a speed nobody can read.
 *
 * One id, because only one of these may ever be on a page: a confirmation and
 * a chooser stacked on each other would be two answers to the same question.
 */
function panel(s, still, layout) {
  const el = document.createElement("div");
  el.id = TOAST_ID;
  Object.assign(el.style, {
    position: "fixed",
    zIndex: "2147483647",
    right: "18px",
    bottom: "18px",
    alignItems: "center",
    gap: "12px",
    borderRadius: "16px",
    font: `400 13px/1.4 ${SANS}`,
    color: s.ink,
    background: s.glass,
    border: `1px solid ${s.edge}`,
    boxShadow: s.lift,
    backdropFilter: "blur(24px) saturate(180%)",
    WebkitBackdropFilter: "blur(24px) saturate(180%)",
    opacity: still ? "1" : "0",
    transform: still ? "none" : "translateY(10px)",
    transition: still
      ? "none"
      : "opacity 160ms cubic-bezier(.32,.72,0,1), transform 160ms cubic-bezier(.32,.72,0,1)",
    ...layout,
  });
  return el;
}

/** Brings a freshly built panel in, or simply leaves it where it already is. */
function arrive(el, still) {
  document.documentElement.appendChild(el);
  if (still) return;
  requestAnimationFrame(() => {
    el.style.opacity = "1";
    el.style.transform = "translateY(0)";
  });
}

// ---- the toast ----
//
// It does not say "saved". It says what the thing was and what it will cost to
// read, because that is the first useful fact about a capture, and it offers a
// way back out - which is the difference between a control someone trusts and
// one they hesitate over.

function toast({ title, detail, glyph = "saved", tone = "ok", undo = null, later = null }) {
  document.getElementById(TOAST_ID)?.remove();
  const s = skin();
  const still = stillness();

  const el = panel(s, still, { maxWidth: "330px", display: "flex", padding: "12px 14px" });

  el.appendChild(tileEl(tone === "ok" ? s.seen : s.cooling, GLYPH[glyph] ?? GLYPH.saved, s.ground));

  const text = document.createElement("div");
  Object.assign(text.style, { flex: "1", minWidth: "0" });

  const heading = document.createElement("div");
  Object.assign(heading.style, { fontWeight: "600", letterSpacing: "-0.01em" });
  heading.textContent = title;
  text.appendChild(heading);

  if (detail) {
    const sub = document.createElement("div");
    Object.assign(sub.style, { fontSize: "11.5px", color: s.soft, marginTop: "1px" });
    sub.textContent = detail;
    text.appendChild(sub);
  }
  el.appendChild(text);

  let dismissAt = 2400;

  /** The quiet text buttons at the end of the row. Two at most. */
  const quiet = (label) => {
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = label;
    Object.assign(button.style, {
      flex: "none",
      border: "0",
      background: "transparent",
      color: s.soft,
      font: `500 12.5px ${SANS}`,
      cursor: "pointer",
      padding: "4px 2px",
    });
    ringed(button, s.seen);
    button.addEventListener("mouseenter", () => (button.style.color = s.ink));
    button.addEventListener("mouseleave", () => (button.style.color = s.soft));
    return button;
  };

  const tail = document.createElement("span");
  Object.assign(tail.style, { flex: "none", display: "flex", gap: "10px" });

  // **Later, offered at the one moment it is obviously wanted.**
  //
  // Wanting to come back to something is the commonest thought a person has
  // about a page, and until this existed the only way to say it was: save,
  // open the popup, find the row, press the bell. Three surfaces for one
  // sentence. It is offered here and nowhere louder - no default, no
  // pre-selection, and it costs nothing to ignore.
  if (later) {
    const button = quiet("Later");
    button.addEventListener("click", () => {
      clearTimeout(going);
      askWhen(el, later, s);
    });
    tail.appendChild(button);
    dismissAt = 5000;
  }

  if (undo) {
    const button = quiet("Undo");
    button.addEventListener("click", async () => {
      button.disabled = true;
      button.textContent = "Undoing…";
      await undo();
      el.remove();
    });
    tail.appendChild(button);
    // Long enough to notice the offer, short enough not to sit in the way.
    dismissAt = 5000;
  }

  if (later || undo) el.appendChild(tail);

  arrive(el, still);

  // Held rather than fired and forgotten: opening the when-chooser has to be
  // able to stop it, or the panel a reader is reading vanishes mid-choice.
  const going = setTimeout(() => {
    if (!el.isConnected) return;
    if (still) {
      el.remove();
      return;
    }
    el.style.opacity = "0";
    el.style.transform = "translateY(10px)";
    // Matches the transition above with a frame to spare, so the node leaves
    // after the fade rather than during it.
    setTimeout(() => el.remove(), 200);
  }, dismissAt);

  return el;
}

// ---- later, from the page (ADR-0066) ----

/**
 * Turns the confirmation into the three instants a reminder can name.
 *
 * Every control says the instant it sets rather than a word for it (ADR-0044):
 * "Tonight" is a different time at four in the afternoon and at eleven at
 * night, and `whenChoices` already rolls a time that has gone to the next day.
 * A button labelled only "Tonight" at 11pm would be a button that fires
 * immediately.
 *
 * Nothing here decides anything. The instant is arithmetic on the reader's own
 * clock; the fact that they asked is an op, and the core settles the rest.
 */
async function askWhen(was, capture, s) {
  const still = stillness();
  const { whenChoices } = await calendar();
  if (!was.isConnected) return;

  // A fresh panel rather than the confirmation emptied out: it is a different
  // thing being said, and reusing the node would carry its layout and its
  // half-finished fade along with it.
  was.remove();
  const el = panel(s, still, { display: "block", maxWidth: "290px", padding: "12px 12px 8px" });

  const heading = document.createElement("div");
  Object.assign(heading.style, {
    font: `400 9.5px ${MONO}`,
    letterSpacing: "0.13em",
    textTransform: "uppercase",
    color: s.faint,
    padding: "0 2px 8px",
  });
  heading.textContent = "Bring this back";
  el.appendChild(heading);

  for (const choice of whenChoices()) {
    const row = document.createElement("button");
    row.type = "button";
    Object.assign(row.style, {
      display: "flex",
      width: "100%",
      alignItems: "baseline",
      justifyContent: "space-between",
      gap: "12px",
      border: "0",
      background: "transparent",
      color: s.ink,
      font: `500 13px ${SANS}`,
      textAlign: "left",
      padding: "8px 8px",
      borderRadius: "10px",
      cursor: "pointer",
      transition: still ? "none" : "background 120ms cubic-bezier(.32,.72,0,1)",
    });
    ringed(row, s.seen);
    row.addEventListener("mouseenter", () => (row.style.background = s.edge));
    row.addEventListener("mouseleave", () => (row.style.background = "transparent"));

    const label = document.createElement("span");
    label.textContent = choice.label;

    // The instant, beside the word rather than behind a tooltip. This is the
    // whole of ADR-0044 in one element.
    const says = document.createElement("span");
    Object.assign(says.style, { font: `400 11px ${SANS}`, color: s.soft, flex: "none" });
    says.textContent = choice.says;

    row.append(label, says);

    row.addEventListener("click", async () => {
      el.remove();
      const result = await ask({
        cmd: "setReminder",
        capture,
        atMs: choice.when.getTime(),
      });
      if (result?.error) {
        toast({ title: "Could not set that", detail: result.error, glyph: "warn", tone: "error" });
        return;
      }
      toast({
        title: `Back to this ${choice.says}`,
        detail: "It will wait in your library until then",
        glyph: "later",
        undo: async () => {
          await ask({ cmd: "clearReminder", capture });
        },
      });
    });
    el.appendChild(row);
  }

  arrive(el, still);
}

/**
 * Taking a save back.
 *
 * There is no delete op and there will not be one: the log is append-only, so
 * "undo" is a later fact rather than an erasure. Archiving is that fact - the
 * capture leaves the inbox, the record that it was ever saved survives, and a
 * second device replaying the log reaches the same answer.
 */
function undoing(capture) {
  return async () => {
    const result = await ask({ cmd: "triage", capture, state: "archived" });
    if (result?.error) {
      toast({ title: "Could not undo that", detail: result.error, glyph: "warn", tone: "error" });
    }
  };
}

// ---- capture ----

async function capturePage() {
  try {
    const { extract } = await extractor();
    const extracted = await extract(document, location.href);

    // A page with no readable body is still worth keeping, just not as reading.
    if (extracted.words < 20 && extracted.kind === "article") extracted.kind = "bookmark";

    const result = await ask({ cmd: "save", extracted });
    if (result?.error) throw new Error(result.error);

    // **No undo on this one.** `undoing` archives the capture it is handed, and
    // the capture here is the one the reader saved deliberately some other day.
    // Offering to undo a save that did not happen would throw away the original.
    if (result.already) {
      toast({
        title: "Already in your brain",
        detail: `Kept as “${result.already.title}” - nothing new was written`,
        glyph: "saved",
      });
      return;
    }

    toast({
      title: extracted.title || "Saved to your brain",
      detail: describe(extracted, result.minutes),
      glyph: glyphFor(extracted.kind),
      undo: undoing(result.capture),
      later: result.capture,
    });
  } catch (error) {
    console.error("[constellation]", error);
    toast({ title: "Could not save this page", detail: error.message, glyph: "warn", tone: "error" });
  }
}

async function captureSelection() {
  const selected = String(window.getSelection() ?? "").trim();
  if (!selected) {
    toast({ title: "Nothing selected", detail: "Highlight some text first", glyph: "warn", tone: "error" });
    return;
  }

  try {
    const { extractSelection } = await extractor();
    const extracted = await extractSelection(selected, document, location.href);

    const result = await ask({ cmd: "save", extracted });
    if (result?.error) throw new Error(result.error);

    // The same passage, kept once. See the note in `capturePage`.
    if (result.already) {
      toast({
        title: "Already saved",
        detail: "This exact passage is in your brain already",
        glyph: "saved",
      });
      return;
    }

    toast({
      title: "Passage saved",
      detail: describe(extracted, result.minutes),
      glyph: "selection",
      undo: undoing(result.capture),
      later: result.capture,
    });
  } catch (error) {
    console.error("[constellation]", error);
    toast({ title: "Could not save that", detail: error.message, glyph: "warn", tone: "error" });
  }
}

/**
 * Keeps a link without opening it.
 *
 * The way a lecture is actually kept: you are looking at a feed, a search
 * result, a reading list, and the thing you want is one of twenty links on the
 * page. Loading it to save it is the opposite of watching it later - it costs
 * the bandwidth, the autoplay and the attention the whole gesture was avoiding.
 *
 * There is no document to read, so there is no body, no word count and no
 * runtime: `kindOfUrl` answers from the address alone and anything it cannot
 * name is a bookmark. The hash is of the address, which is what `extract`
 * already falls back to for a page with no text, so a link kept twice is
 * recognised as the same thing.
 */
async function captureLink(href, text) {
  try {
    const { kindOfUrl, hash } = await extractor();
    const kind = kindOfUrl(href) ?? "bookmark";
    const title = (text || "").trim() || new URL(href).hostname.replace(/^www\./, "");

    const extracted = {
      title,
      url: href,
      kind,
      text: "",
      words: 0,
      seconds: null,
      contentHash: await hash(href),
    };

    const result = await ask({ cmd: "save", extracted });
    if (result?.error) throw new Error(result.error);

    if (result.already) {
      toast({
        title: "Already in your brain",
        detail: `Kept as “${result.already.title}” - nothing new was written`,
        glyph: glyphFor(kind),
      });
      return;
    }

    toast({
      title,
      detail: kind === "video" ? "Kept to watch later" : "Kept to open later",
      glyph: glyphFor(kind),
      undo: undoing(result.capture),
      later: result.capture,
    });
  } catch (error) {
    console.error("[constellation]", error);
    toast({ title: "Could not keep that link", detail: error.message, glyph: "warn", tone: "error" });
  }
}

/**
 * "Not now" - said about the page in front of the reader, in one gesture.
 *
 * A reminder names a capture and never a bare url, deliberately: reminding
 * somebody about a page they never saved would put that page's address and
 * title into the log through a second door, and the capture flow is the only
 * one (see `ReminderSet` in `op.rs`). So this saves first and asks second, and
 * a page already saved is found by its hash rather than saved twice.
 */
async function remindHere() {
  try {
    const { extract } = await extractor();
    const extracted = await extract(document, location.href);
    if (extracted.words < 20 && extracted.kind === "article") extracted.kind = "bookmark";

    const result = await ask({ cmd: "save", extracted });
    if (result?.error) throw new Error(result.error);

    const el = toast({
      title: extracted.title || "This page",
      detail: describe(extracted, result.minutes),
      glyph: glyphFor(extracted.kind),
    });
    await askWhen(el, result.capture, skin());
  } catch (error) {
    console.error("[constellation]", error);
    toast({ title: "Could not do that", detail: error.message, glyph: "warn", tone: "error" });
  }
}

// ---- marking a passage (ADR-0007) ----
//
// A highlight is a passage plus **how to find it again**, because a character
// offset stops being true the moment a page re-renders (I-7). The anchor is the
// W3C annotation model's: the exact text, a little of what came before and
// after to tell repeats apart, and the offset as a starting guess rather than
// as the answer.

/** How much context to keep on each side. Enough to disambiguate, not a copy. */
const PAD = 40;

/** Every text node in document order, which is the order a reader reads in. */
function textNodes() {
  const walk = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
    acceptNode(node) {
      // Script and style text is not on the page, and a highlight anchored in
      // it could never be found by somebody reading.
      const tag = node.parentElement?.tagName;
      if (tag === "SCRIPT" || tag === "STYLE" || tag === "NOSCRIPT") {
        return NodeFilter.FILTER_REJECT;
      }
      return node.nodeValue?.length ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_REJECT;
    },
  });
  const nodes = [];
  for (let node = walk.nextNode(); node; node = walk.nextNode()) nodes.push(node);
  return nodes;
}

/** The whole page as one string, and where each node starts in it. */
function pageText() {
  const nodes = textNodes();
  let text = "";
  const starts = [];
  for (const node of nodes) {
    starts.push(text.length);
    text += node.nodeValue;
  }
  return { nodes, starts, text };
}

/**
 * Turns a live selection into an anchor, or null when there is nothing to mark.
 *
 * The offset is computed over the page's own text nodes rather than over
 * `innerText`, because `innerText` inserts whitespace that exists in the
 * rendering and not in the DOM — so an offset taken from it points a little
 * further along every time, and the error grows down the page.
 */
function anchorOf(range) {
  const exact = String(range).trim();
  if (!exact) return null;

  const { nodes, starts, text } = pageText();
  const where = nodes.indexOf(range.startContainer);
  // A selection starting in an element rather than a text node: fall back to
  // the first occurrence, which the prefix and suffix still disambiguate.
  const start =
    where >= 0 ? starts[where] + range.startOffset : Math.max(0, text.indexOf(exact));

  return {
    exact,
    prefix: text.slice(Math.max(0, start - PAD), start),
    suffix: text.slice(start + exact.length, start + exact.length + PAD),
    startHint: start,
  };
}

/**
 * Finds an anchored passage again, or null.
 *
 * Three attempts, weakest last: where it was, then next to the context it
 * remembers, then anywhere at all. A page that added a paragraph moves every
 * later offset, which is exactly what the prefix and suffix are for.
 */
function findAnchor(text, anchor) {
  const { exact, prefix = "", suffix = "", startHint = 0 } = anchor;
  if (!exact) return -1;

  if (text.startsWith(exact, startHint)) return startHint;

  if (prefix) {
    const near = text.indexOf(prefix + exact);
    if (near >= 0) return near + prefix.length;
  }
  if (suffix) {
    const near = text.indexOf(exact + suffix);
    if (near >= 0) return near;
  }
  return text.indexOf(exact);
}

/** Marks the selection, saving the page first if it was never saved. */
async function markSelection(means) {
  const selection = window.getSelection();
  const range = selection && !selection.isCollapsed ? selection.getRangeAt(0) : null;
  const anchor = range ? anchorOf(range) : null;
  if (!anchor) {
    toast({ title: "Nothing selected", detail: "Select a passage first", glyph: "warn", tone: "error" });
    return;
  }

  try {
    const { extract } = await extractor();
    const extracted = await extract(document, location.href);
    const result = await ask({ cmd: "mark", extracted, ...anchor, means });
    if (result?.error) throw new Error(result.error);

    paint(anchor, means);
    toast({
      title: MEANS[means].said,
      detail: `Marked in “${extracted.title || "this page"}”`,
      glyph: "selection",
    });
  } catch (error) {
    console.error("[constellation]", error);
    toast({ title: "Could not mark that", detail: error.message, glyph: "warn", tone: "error" });
  }
}

/**
 * The three meanings, and the words for them.
 *
 * **Meanings, not colours.** The core stores `important`, `confusing` or
 * `known` precisely so this can drive scheduling later; a control that said
 * "yellow" would have thrown that away at the only moment the reader knew what
 * they meant.
 */
const MEANS = {
  important: { label: "Important", said: "Marked as important", tint: "seen" },
  confusing: { label: "Confusing", said: "Marked as not understood yet", tint: "cooling" },
  known: { label: "Known", said: "Marked as already known", tint: "mastered" },
};

/** Draws a mark over a passage that is on the page right now. */
function paint(anchor, means) {
  const { nodes, starts, text } = pageText();
  const at = findAnchor(text, anchor);
  if (at < 0) return false;

  const end = at + anchor.exact.length;
  const s = skin();
  const tint = s[MEANS[means]?.tint ?? "seen"] ?? s.seen;

  // Node by node, because a passage crosses element boundaries as often as not
  // and one range wrapping several parents cannot be surrounded in one go.
  for (let i = 0; i < nodes.length; i++) {
    const from = starts[i];
    const to = from + nodes[i].nodeValue.length;
    if (to <= at || from >= end) continue;

    const range = document.createRange();
    range.setStart(nodes[i], Math.max(0, at - from));
    range.setEnd(nodes[i], Math.min(nodes[i].nodeValue.length, end - from));

    const mark = document.createElement("mark");
    mark.dataset.constellation = means;
    Object.assign(mark.style, {
      background: "transparent",
      color: "inherit",
      // **Underlined, never filled.** A block of colour over somebody else's
      // page is vandalism, and it destroys the contrast the page was designed
      // with. A line under it says the same thing and changes nothing else.
      borderBottom: `2px solid ${tint}`,
      borderRadius: "0",
    });
    try {
      range.surroundContents(mark);
    } catch {
      // A range that partially selects a non-text node cannot be surrounded.
      // Skipping it leaves the rest of the passage marked, which is better
      // than throwing away the whole mark.
    }
  }
  return true;
}

/**
 * Draws back what was marked here before — **and only on a page already saved.**
 *
 * The worker answers from the library it already holds, so a page the reader is
 * merely looking at is never read, hashed or extracted to find out whether it
 * is interesting. On every other page this costs one message and does nothing.
 */
async function paintSaved() {
  try {
    // One question for both jobs: whether this page is kept, and whether the
    // button belongs here. See `savedHere` in the worker.
    const answer = await readPill();
    drawPill();

    const capture = answer?.capture;
    if (!capture) return;
    const marks = await ask({ cmd: "highlights", capture });
    if (!Array.isArray(marks)) return;
    for (const mark of marks) paint(mark, mark.means);
  } catch {
    // Never let this break a page. Nothing the reader asked for is happening.
  }
}

// ---- the button on the page (ADR-0079) ----
//
// Every other way into this product is invisible until you already know it is
// there: three keyboard shortcuts nobody was told about, a context menu that
// needs a right-click first, and a bubble that only exists while text is
// selected. The toolbar icon is the one visible door, and it costs a click and
// a popup to reach a button that saves the page.
//
// So: one small control, on the page, that saves what you are reading.
//
// ## Why it sits opposite the confirmation
//
// Every third site puts a chat bubble in the bottom-right, and the toast is
// already there. The thing you press and the thing that answers must not share
// a corner, or pressing it makes it vanish under its own reply.
//
// ## Why this one gets a shadow root and the toast does not
//
// The rest of this file repeats popup.css by hand in inline styles, which is
// the right trade for something that lives 2.4 seconds. **Inline styles lose
// to `!important`**, and a rule like `button { font-size: 24px !important }`
// is ordinary on the web. A toast can afford to look wrong somewhere for two
// seconds; a control that sits on every page for a whole visit cannot, so this
// one is isolated where page CSS cannot reach it at all.
//
// ## What it will never show
//
// **A count.** Not what is due, not what is waiting, not a badge. This is in
// front of the reader on every page they open, and a number there that can be
// fallen behind on is a nag forty times a day - the same rule the home screen
// widget is held to, for the same reason.

/** The product mark: three stars and the line between two of them. */
const MARK =
  '<circle cx="6" cy="17" r="1.6"/><circle cx="12" cy="7" r="1.6"/>' +
  '<circle cx="18.5" cy="14" r="1.6"/><path d="M7.4 15.9 10.8 8.4"/>';

/** What the worker said about this page. Null until it has been asked. */
let pillState = null;

function hidePill() {
  document.getElementById(PILL_ID)?.remove();
}

/** Asks the worker what this page is, and whether the button belongs here. */
async function readPill() {
  try {
    const answer = await ask({ cmd: "savedHere", url: location.href });
    pillState = {
      ...(answer?.pill ?? { on: false, here: false }),
      capture: answer?.capture ?? null,
    };
    return answer;
  } catch {
    pillState = null;
    return null;
  }
}

/**
 * Draws it, or removes it where it is not wanted.
 *
 * Idempotent, because it is redrawn after a save: the label is the whole of
 * this control state, and it has to change from *Save this page* to *Saved*.
 */
function drawPill() {
  hidePill();
  if (!pillState?.on || pillState.here) return;
  if (!document.documentElement) return;

  const s = skin();
  const still = stillness();
  const saved = Boolean(pillState.capture);

  const host = document.createElement("div");
  host.id = PILL_ID;
  Object.assign(host.style, {
    position: "fixed",
    left: "18px",
    bottom: "18px",
    // One below the toast, so a confirmation is never covered by the thing
    // that caused it.
    zIndex: "2147483646",
  });

  // Open rather than closed: a closed root hides nothing from a page that can
  // already see the host, and would hide this from a debugger and a harness
  // for no gain.
  const root = host.attachShadow ? host.attachShadow({ mode: "open" }) : host;

  const style = document.createElement("style");
  style.textContent = [
    ":host { all: initial; }",
    "* { box-sizing: border-box; margin: 0; font-family: " + SANS + "; }",
    ".bar { display: flex; align-items: center; gap: 2px; padding: 4px;",
    "  border-radius: 999px; background: " + s.glass + ";",
    "  border: 1px solid " + s.edge + "; box-shadow: " + s.lift + ";",
    "  backdrop-filter: blur(22px) saturate(180%);",
    "  -webkit-backdrop-filter: blur(22px) saturate(180%);",
    "  opacity: .55;",
    "  transition: " + (still ? "none" : "opacity 140ms cubic-bezier(.32,.72,0,1)") + "; }",
    ".bar:hover, .bar:focus-within { opacity: 1; }",
    "button { display: flex; align-items: center; gap: 8px; border: 0;",
    "  background: transparent; cursor: pointer; color: " + s.ink + ";",
    "  font: 500 13px " + SANS + "; padding: 7px 12px;",
    "  border-radius: 999px; white-space: nowrap; }",
    "button:hover { background: " + s.edge + "; }",
    "button:focus-visible { outline: 2px solid " + s.seen + "; outline-offset: 2px; }",
    ".word { max-width: 0; overflow: hidden; opacity: 0;",
    "  transition: " + (still ? "none" : "max-width 180ms cubic-bezier(.32,.72,0,1), opacity 140ms") + "; }",
    ".bar:hover .word, .bar:focus-within .word { max-width: 150px; opacity: 1; }",
    ".more { padding: 7px 10px; color: " + s.soft + "; font-size: 15px; line-height: 1; }",
    "svg { width: 16px; height: 16px; display: block; flex: none; fill: none;",
    "  stroke: currentColor; stroke-width: 2; stroke-linecap: round;",
    "  stroke-linejoin: round; }",
    ".menu { position: fixed; bottom: 66px; left: 18px; min-width: 210px;",
    "  padding: 5px; border-radius: 14px; background: " + s.glass + ";",
    "  border: 1px solid " + s.edge + "; box-shadow: " + s.lift + ";",
    "  backdrop-filter: blur(22px) saturate(180%);",
    "  -webkit-backdrop-filter: blur(22px) saturate(180%); }",
    ".menu button { width: 100%; justify-content: flex-start; border-radius: 10px;",
    "  font-weight: 400; font-size: 12.5px; color: " + s.soft + "; }",
    ".menu button:hover { color: " + s.ink + "; }",
    "[hidden] { display: none !important; }",
  ].join("\n");
  root.appendChild(style);

  const bar = document.createElement("div");
  bar.className = "bar";

  // **One click saves.** Not click-to-expand-then-click, which would be one
  // press worse than the toolbar icon this exists to beat. The mark is always
  // there; the word arrives under the pointer.
  const keep = document.createElement("button");
  keep.type = "button";
  keep.className = "keep";
  keep.setAttribute("aria-label", saved ? "Already saved" : "Save this page");
  keep.innerHTML =
    "<svg viewBox=\"0 0 24 24\">" + (saved ? GLYPH.saved : MARK) + "</svg>" +
    "<span class=\"word\">" + (saved ? "Saved" : "Save this page") + "</span>";

  if (!saved) {
    keep.addEventListener("click", async () => {
      await capturePage();
      // Asked again rather than assumed: a save that found a duplicate wrote
      // nothing, and the pill has to say what is true either way.
      await readPill();
      drawPill();
    });
  }

  const more = document.createElement("button");
  more.type = "button";
  more.className = "more";
  more.setAttribute("aria-label", "More ways to keep this");
  more.setAttribute("aria-expanded", "false");
  more.textContent = "⋯";

  const menu = document.createElement("div");
  menu.className = "menu";
  menu.hidden = true;

  const item = (label, onPick) => {
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = label;
    button.addEventListener("click", onPick);
    menu.appendChild(button);
    return button;
  };

  // **Both escapes, and they are the reason this may be on by default.** A
  // control that cannot be dismissed is not a convenience.
  item("Bring it back later", async () => {
    menu.hidden = true;
    await remindHere();
  });
  item("Hide it on this site", async () => {
    await ask({ cmd: "pillSet", hideHost: location.hostname });
    hidePill();
  });
  item("Turn it off everywhere", async () => {
    await ask({ cmd: "pillSet", on: false });
    hidePill();
  });

  more.addEventListener("click", () => {
    menu.hidden = !menu.hidden;
    more.setAttribute("aria-expanded", String(!menu.hidden));
  });

  bar.append(keep, more);
  root.append(bar, menu);
  document.documentElement.appendChild(host);
}

// ---- the selection bubble ----
//
// Appears under a selection so saving a passage costs one click rather than a
// right-click and a menu. It is the highest-frequency action in the product, so
// it gets the shortest path.
//
// The three emphasis meanings - important, confusing, already known - were
// unbuilt until 20 Sep 2026, because recording one means writing a
// `HighlightAdded` op with a `TextAnchor` that can find the passage again
// after the page re-renders (I-7), and a control that saved an emphasis nobody
// could locate later would be worse than no control.
//
// `anchorOf` above is that decision: the W3C annotation model's exact text plus
// a little context either side, with the offset as a guess rather than as the
// answer. `findAnchor` is the other half, and it is the one that has to survive
// a page that changed underneath it.

function hideButton() {
  document.getElementById(BUTTON_ID)?.remove();
}

function showButton(rect) {
  hideButton();
  const s = skin();

  const bubble = document.createElement("div");
  bubble.id = BUTTON_ID;
  Object.assign(bubble.style, {
    position: "absolute",
    zIndex: "2147483646",
    left: `${window.scrollX + rect.left}px`,
    top: `${window.scrollY + rect.bottom + 9}px`,
    display: "flex",
    alignItems: "center",
    gap: "2px",
    padding: "5px",
    borderRadius: "15px",
    background: s.glass,
    border: `1px solid ${s.edge}`,
    boxShadow: s.lift,
    backdropFilter: "blur(22px) saturate(180%)",
    WebkitBackdropFilter: "blur(22px) saturate(180%)",
  });

  const send = document.createElement("button");
  send.type = "button";
  Object.assign(send.style, {
    display: "flex",
    alignItems: "center",
    gap: "7px",
    border: "0",
    background: "transparent",
    color: s.ink,
    font: `500 13px ${SANS}`,
    padding: "7px 12px",
    borderRadius: "11px",
    cursor: "pointer",
  });
  send.innerHTML =
    `<svg viewBox="0 0 24 24" style="width:15px;height:15px;fill:none;stroke:currentColor;` +
    `stroke-width:2;stroke-linecap:round"><path d="M12 6v12"/><path d="M6 12h12"/></svg>`;
  send.appendChild(document.createTextNode("Send to brain"));
  ringed(send, s.seen);

  // mousedown, not click: clicking would first collapse the selection we are
  // trying to save.
  send.addEventListener("mousedown", (event) => {
    event.preventDefault();
    event.stopPropagation();
    captureSelection();
    hideButton();
  });

  const hint = document.createElement("span");
  Object.assign(hint.style, {
    font: `400 9.5px ${MONO}`,
    letterSpacing: "0.13em",
    textTransform: "uppercase",
    color: s.faint,
    padding: "0 9px 0 3px",
  });
  hint.textContent = "Alt+S saves the page";

  // **The three meanings, beside the save rather than behind it.** Marking why
  // a passage matters is the thing this product can do that a bookmark cannot,
  // and it was a control that did not exist. Each one saves the page too, so a
  // reader who never pressed Save still ends up with the passage in context.
  const marks = document.createElement("span");
  Object.assign(marks.style, { display: "flex", alignItems: "center", gap: "2px" });

  for (const [means, spec] of Object.entries(MEANS)) {
    const mark = document.createElement("button");
    mark.type = "button";
    mark.title = `${spec.label} — saves the page and marks this passage`;
    Object.assign(mark.style, {
      border: "0",
      background: "transparent",
      color: s.soft,
      font: `500 12px ${SANS}`,
      padding: "7px 9px",
      borderRadius: "11px",
      cursor: "pointer",
      // The meaning's own colour, under the word, exactly as it will appear on
      // the page once it is marked. The control looks like its result.
      borderBottom: `2px solid ${s[spec.tint] ?? s.seen}`,
    });
    mark.textContent = spec.label;
    ringed(mark, s[spec.tint] ?? s.seen);
    mark.addEventListener("mousedown", (event) => {
      event.preventDefault();
      event.stopPropagation();
      markSelection(means);
      hideButton();
    });
    marks.appendChild(mark);
  }

  const rule = document.createElement("span");
  Object.assign(rule.style, {
    width: "1px",
    height: "18px",
    margin: "0 3px",
    background: s.edge,
  });

  bubble.append(send, rule, marks, hint);
  document.body.appendChild(bubble);
}

document.addEventListener("selectionchange", () => {
  const selection = window.getSelection();
  const text = String(selection ?? "").trim();

  // Short selections are usually accidental drags, not intent.
  if (!selection || selection.isCollapsed || text.length < 12) {
    hideButton();
    return;
  }

  try {
    const rect = selection.getRangeAt(0).getBoundingClientRect();
    if (rect.width === 0 && rect.height === 0) {
      hideButton();
      return;
    }
    showButton(rect);
  } catch {
    hideButton();
  }
});

document.addEventListener("scroll", hideButton, { passive: true });

// **One control at a time.** The bubble offers sending the passage and the
// pill offers saving the page, inches apart, and a reader mid-selection is
// deciding about the passage. The pill comes back when the selection goes.
document.addEventListener("selectionchange", () => {
  const selected = String(window.getSelection() ?? "").trim().length >= 12;
  if (selected) hidePill();
  else if (!document.getElementById(PILL_ID)) drawPill();
});

// ---- messages from the service worker ----

chrome.runtime.onMessage.addListener((message) => {
  if (message?.cmd === "capturePage") capturePage();
  if (message?.cmd === "captureSelection") captureSelection();
  if (message?.cmd === "captureLink") captureLink(message.href, message.text);
  if (message?.cmd === "remindHere") remindHere();
  // No async reply, so no need to hold the channel open.
  return false;
});

// ---- and what was marked here before ----
//
// Last, and deliberately not awaited by anything: a page the reader saved
// should show its marks, and a page they did not should be untouched and
// unexamined. `paintSaved` asks the worker one question and stops there when
// the answer is no.
paintSaved();
