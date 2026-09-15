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

// ---- the selection bubble ----
//
// Appears under a selection so saving a passage costs one click rather than a
// right-click and a menu. It is the highest-frequency action in the product, so
// it gets the shortest path.
//
// The design has three emphasis colours here - important, confusing, already
// known - and they are deliberately not built yet. Recording one means writing
// a `HighlightAdded` op, which needs a `TextAnchor` that can find the passage
// again after the page re-renders, and how anchors are made is still an open
// decision (invariant I-7). A control that saved an emphasis nobody could
// locate later would be worse than no control.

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

  bubble.append(send, hint);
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
