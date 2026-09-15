// What is fading — the page a companion notification opens.
//
// A notification has room for one sentence. This is the list that sentence was
// summarising, and it exists because "twelve things you know will have faded by
// Friday" is evidence a reader can act on, where a streak is a number that grows
// more frightening on a morning when nothing about them changed (ADR-0035).
//
// Renders and decides nothing. `forgetting` picks what is here and orders it;
// this file turns that into rows. If it ever starts choosing, that choice
// belongs in the core, where the phone can reach it too.

const $ = (id) => document.getElementById(id);

const ask = (cmd, extra = {}) => chrome.runtime.sendMessage({ cmd, ...extra });

/**
 * Concept ids are namespaced slugs (`quant/arithmetic/ratio-proportion`).
 * The last segment is the name; the rest is filing, and filing is not a label.
 *
 * The same rule as `conceptName` in popup.js. It is repeated rather than
 * shared because these are two pages, not a bundle, and a `lib/` module for one
 * seven-line function would be the first step toward a build step the README
 * says this folder does not have.
 */
function conceptName(id) {
  const leaf = id.split("/").pop() ?? id;
  return leaf.replace(/-/g, " ").replace(/^./, (c) => c.toUpperCase());
}

/**
 * Recall as a whole percent.
 *
 * Floored, never rounded up. 89.6% shown as 90% is a claim about somebody's
 * memory that is better than the evidence, and every number on this page has to
 * survive being checked.
 */
const percent = (recall) => `${Math.floor(recall * 100)}%`;

/**
 * The headline, which is the whole point of the page.
 *
 * Says the count and what is being lost, in that order, and says nothing else.
 * No exhortation, no "don't break your run", no time pressure that the data
 * does not support — the fact is enough, and the fact is that these are things
 * the reader *knew*.
 */
function headline(count) {
  if (count === 1) return "One thing you knew is starting to fade";
  return `${count} things you knew are starting to fade`;
}

function row({ concept, recall }) {
  const li = document.createElement("li");
  li.className = "fading-row";

  const pip = document.createElement("span");
  pip.className = "fading-pip";
  li.appendChild(pip);

  const text = document.createElement("div");
  text.className = "fading-text";

  const title = document.createElement("div");
  title.className = "fading-title";
  title.textContent = conceptName(concept);
  // The full id on hover, because the leaf alone can be ambiguous across
  // domains and the row itself has no room to disambiguate.
  title.title = concept;
  text.appendChild(title);

  const note = document.createElement("div");
  note.className = "fading-note";
  note.textContent = "reviewing this is what stops it";
  text.appendChild(note);

  li.appendChild(text);

  const figure = document.createElement("span");
  figure.className = "fading-recall";
  figure.textContent = percent(recall);
  // Read out as a sentence, since "61%" alone tells a screen reader nothing.
  figure.setAttribute("aria-label", `${percent(recall)} recall`);
  li.appendChild(figure);

  return li;
}

async function draw() {
  let slipping;
  try {
    slipping = await ask("fading");
  } catch (error) {
    return fault(String(error?.message ?? error));
  }

  if (slipping?.error) return fault(slipping.error);
  if (!Array.isArray(slipping)) return fault("The core answered something unexpected.");

  // Silence is the common case and it is correct. A page that finds something
  // to worry about every single day is one that is making things up.
  if (slipping.length === 0) {
    $("headline").textContent = "Nothing is fading";
    $("standfirst").textContent = "";
    $("empty").hidden = false;
    return;
  }

  $("headline").textContent = headline(slipping.length);
  $("standfirst").textContent =
    "Ordered by how far gone each one is. The figure is what the forgetting " +
    "curve says you would recall right now, not a prediction about the future.";

  const rows = $("rows");
  for (const item of slipping) rows.appendChild(row(item));
}

function fault(message) {
  const el = $("fault");
  el.textContent = message;
  el.hidden = false;
  $("headline").textContent = "This page could not be drawn";
  $("standfirst").textContent = "";
}

draw();
