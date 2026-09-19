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

/** Loaded lazily so the extractor's cost is paid only by pages that get saved. */
async function extractor() {
  return import(chrome.runtime.getURL("src/lib/extract.js"));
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
};

// ---- the toast ----
//
// It does not say "saved". It says what the thing was and what it will cost to
// read, because that is the first useful fact about a capture, and it offers a
// way back out - which is the difference between a control someone trusts and
// one they hesitate over.

function toast({ title, detail, glyph = "saved", tone = "ok", undo = null }) {
  document.getElementById(TOAST_ID)?.remove();
  const s = skin();
  const still = stillness();

  const el = document.createElement("div");
  el.id = TOAST_ID;
  Object.assign(el.style, {
    position: "fixed",
    zIndex: "2147483647",
    right: "18px",
    bottom: "18px",
    maxWidth: "330px",
    display: "flex",
    alignItems: "center",
    gap: "12px",
    padding: "12px 14px",
    borderRadius: "16px",
    font: `400 13px/1.4 ${SANS}`,
    color: s.ink,
    background: s.glass,
    border: `1px solid ${s.edge}`,
    boxShadow: s.lift,
    backdropFilter: "blur(24px) saturate(180%)",
    WebkitBackdropFilter: "blur(24px) saturate(180%)",
    // Reduced motion loses the travel and nothing else: the toast still
    // appears, still says the same thing, and still holds for as long. Making
    // it *faster* would be the wrong answer - there would be movement, just
    // movement nobody asked for at a speed nobody can read.
    opacity: still ? "1" : "0",
    transform: still ? "none" : "translateY(10px)",
    transition: still
      ? "none"
      : "opacity 160ms cubic-bezier(.32,.72,0,1), transform 160ms cubic-bezier(.32,.72,0,1)",
  });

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

  if (undo) {
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = "Undo";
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
    button.addEventListener("click", async () => {
      button.disabled = true;
      button.textContent = "Undoing…";
      await undo();
      el.remove();
    });
    el.appendChild(button);
    // Long enough to notice the offer, short enough not to sit in the way.
    dismissAt = 5000;
  }

  document.documentElement.appendChild(el);
  if (!still) {
    requestAnimationFrame(() => {
      el.style.opacity = "1";
      el.style.transform = "translateY(0)";
    });
  }

  setTimeout(() => {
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

    const minutes = Math.max(1, Math.ceil(extracted.words / 220));
    toast({
      title: extracted.title || "Saved to your brain",
      detail:
        extracted.kind === "bookmark"
          ? "Kept as a bookmark - not much readable text here"
          : `Saved - about ${minutes} min to read`,
      undo: undoing(result.capture),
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
      detail: `${extracted.words} words from ${extracted.title || "this page"}`,
      glyph: "selection",
      undo: undoing(result.capture),
    });
  } catch (error) {
    console.error("[constellation]", error);
    toast({ title: "Could not save that", detail: error.message, glyph: "warn", tone: "error" });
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
    const { capture } = await ask({ cmd: "savedHere", url: location.href });
    if (!capture) return;
    const marks = await ask({ cmd: "highlights", capture });
    if (!Array.isArray(marks)) return;
    for (const mark of marks) paint(mark, mark.means);
  } catch {
    // Never let this break a page. Nothing the reader asked for is happening.
  }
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

// ---- messages from the service worker ----

chrome.runtime.onMessage.addListener((message) => {
  if (message?.cmd === "capturePage") capturePage();
  if (message?.cmd === "captureSelection") captureSelection();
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
