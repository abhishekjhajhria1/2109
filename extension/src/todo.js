// What is waiting on you — the page the companion's daily word opens.
//
// The core decides what is on the list, what order it is in and what each row
// says (ADR-0068). This file draws the rows and hands the reader's answer back.
// Every answer is theirs: open it, bring it back tomorrow, call it done, or
// leave it for today. None of the four is the default and none is louder.
//
// The list the phone sees and this one are the same list, because both are the
// same core asked about the same ops. Nothing here keeps a copy of it.

import { whenChoices } from "./lib/when.js";

const $ = (id) => document.getElementById(id);

const ask = (cmd, extra = {}) => chrome.runtime.sendMessage({ cmd, ...extra });

/** The last segment of a namespaced concept id, said as a name. As fading.js. */
function conceptName(id) {
  const leaf = id.split("/").pop() ?? id;
  return leaf.replace(/-/g, " ").replace(/^./, (c) => c.toUpperCase());
}

function button(label, onClick, title) {
  const b = document.createElement("button");
  b.type = "button";
  b.className = "todo-act";
  b.textContent = label;
  if (title) b.title = title;
  b.addEventListener("click", onClick);
  return b;
}

/**
 * Runs one answer, then redraws from the core.
 *
 * Every button in the row is disabled first, so a double click cannot write
 * two reminders. Redrawn rather than patched: the list is the core's answer,
 * and a page that edits its own copy is a page that will disagree with the
 * phone.
 */
async function answer(li, work) {
  for (const b of li.querySelectorAll("button")) b.disabled = true;
  try {
    const result = await work();
    if (result?.error) throw new Error(result.error);
    await draw();
  } catch (error) {
    for (const b of li.querySelectorAll("button")) b.disabled = false;
    fault(String(error?.message ?? error));
  }
}

/** The answers a row offers, by what it is. */
function answers(item, li) {
  const acts = [];

  if (item.kind === "fading") {
    acts.push(
      button("See them", () => chrome.tabs.create({ url: chrome.runtime.getURL("src/fading.html") })),
    );
  }

  if (item.kind === "review") {
    acts.push(
      button("Review", async () => {
        // Chrome 127 lets an extension page open its own popup. Older builds
        // refuse, and the honest fallback is to say where the button is.
        try {
          await chrome.action.openPopup();
        } catch {
          li.querySelector(".fading-note").textContent =
            "Open Nogging from the toolbar to start.";
        }
      }),
    );
  }

  // Something the reader means to do (ADR-0103). Done is written down and
  // reaches the phone; "not today" below stays on this device.
  if (item.kind === "task" && item.task) {
    acts.push(
      button("Done", () => answer(li, () => ask("taskDone", { task: item.task }))),
    );
  }

  if (item.capture) {
    if (item.url) acts.push(button("Open", () => chrome.tabs.create({ url: item.url })));

    const tomorrow = whenChoices().find((choice) => choice.label === "Tomorrow");
    acts.push(
      button(
        "Tomorrow",
        () => answer(li, () => ask("setReminder", { capture: item.capture, atMs: tomorrow.when.getTime() })),
        `Bring it back ${tomorrow.says}`,
      ),
    );
    acts.push(
      button("Done", () => answer(li, () => ask("triage", { capture: item.capture, state: "archived" })),
        "Archive it. Done with is a real answer."),
    );
    // **What this actually is** (ADR-0070). Not remembering why a thing was
    // saved is most of how a saved thing goes stale, and a title rarely says.
    // Offered and never taken: it spends the reader's own key on a press.
    acts.push(
      button("What is this?", (event) => explain(li, item, event.target),
        "A sentence or two, on your own key"),
    );
  }

  acts.push(button("Not today", () => answer(li, () => ask("notToday", { key: item.key }))));
  return acts;
}

// ---- the reader's own AI, on a saved thing (ADR-0070) ----

/** Writes the answer under the row, saying whose words they are. */
function aiLine(li, text, source) {
  let block = li.querySelector(".todo-ai");
  if (!block) {
    block = document.createElement("div");
    block.className = "todo-ai";
    li.querySelector(".fading-text").appendChild(block);
  }
  block.replaceChildren();

  const said = document.createElement("div");
  said.className = "todo-ai-said";
  said.textContent = text;
  block.appendChild(said);

  if (source) {
    const from = document.createElement("div");
    from.className = "todo-ai-source";
    // It has the title and the address and nothing else — it has not read the
    // page — and saying so is the difference between a summary and a guess.
    from.textContent = "Your AI, from its title — it has not read the page";
    block.appendChild(from);
  }
}

/**
 * Draws an answer already paid for, without asking for another.
 *
 * Runs for every capture row as the list is drawn. The cache is local, so this
 * costs nothing and never opens a socket.
 */
async function alreadyAsked(li, item) {
  try {
    const held = await ask("aiRemembered", { about: "capture", subject: item.capture });
    if (held?.said) aiLine(li, held.said, true);
  } catch {
    // A worker that is not answering is not worth a line on this page: the
    // four answers above it all still work.
  }
}

/** Asks about one capture, and pays for it. */
async function explain(li, item, pressed) {
  const setup = await ask("aiSetup");
  if (!setup?.setup) {
    aiLine(li, "This needs a key of your own. Open Nogging from the toolbar to add one.", false);
    return;
  }

  const was = pressed.textContent;
  pressed.disabled = true;
  pressed.textContent = "Asking…";
  try {
    const answered = await ask("aiAsk", { about: "capture", subject: item.capture });
    if (answered?.error) aiLine(li, answered.error, false);
    else aiLine(li, answered.said, true);
  } finally {
    pressed.disabled = false;
    pressed.textContent = was;
  }
}

function row(item) {
  const li = document.createElement("li");
  li.className = "fading-row todo-row";
  li.dataset.kind = item.kind;

  const pip = document.createElement("span");
  // Only the fading row is about a temperature, so only it is coloured.
  pip.className = item.kind === "fading" ? "fading-pip" : "fading-pip quiet";
  li.appendChild(pip);

  const text = document.createElement("div");
  text.className = "fading-text";

  const title = document.createElement("div");
  title.className = "fading-title";
  title.textContent = item.title;
  title.title = item.concept ? conceptName(item.concept) : item.title;
  text.appendChild(title);

  const note = document.createElement("div");
  note.className = "fading-note";
  note.textContent = item.said;
  text.appendChild(note);

  li.appendChild(text);

  // An answer already bought is theirs to see again without paying twice.
  if (item.capture) alreadyAsked(li, item);

  if (item.minutes) {
    const figure = document.createElement("span");
    figure.className = "fading-recall";
    figure.textContent = `${item.minutes} min`;
    figure.setAttribute("aria-label", `about ${item.minutes} minutes`);
    li.appendChild(figure);
  }

  const acts = document.createElement("div");
  acts.className = "todo-acts";
  for (const act of answers(item, li)) acts.appendChild(act);
  li.appendChild(acts);

  return li;
}

/** A block's start, on this machine's clock: "7:05 pm". */
function clock(ms) {
  return new Date(ms).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
}

/**
 * The rest of today, as the core planned it (ADR-0103) - read-only here: the
 * plan is the core's, and the answers to a task are on its own row above.
 * Absent when the core planned nothing and has nothing to say.
 */
async function drawDay() {
  const section = $("day");
  if (!section) return;
  let day;
  try {
    day = await ask("day");
  } catch {
    section.hidden = true;
    return;
  }
  const blocks = Array.isArray(day?.blocks) ? day.blocks : [];
  if (blocks.length === 0 && !day?.said) {
    section.hidden = true;
    return;
  }
  section.hidden = false;
  $("day-said").textContent = day.said ?? "";
  const rows = $("day-rows");
  rows.replaceChildren();
  for (const block of blocks) {
    const li = document.createElement("li");
    li.className = "fading-row todo-row";
    li.dataset.kind = `day-${block.kind}`;

    const time = document.createElement("span");
    time.className = "todo-day-time";
    time.textContent = clock(block.starts_ms);
    li.appendChild(time);

    const text = document.createElement("div");
    text.className = "fading-text";
    const title = document.createElement("div");
    title.className = "fading-title";
    title.textContent = block.title;
    text.appendChild(title);
    const why = document.createElement("div");
    why.className = "fading-note";
    why.textContent = `${block.minutes} min · ${block.why}`;
    text.appendChild(why);
    li.appendChild(text);
    rows.appendChild(li);
  }
}

async function draw() {
  drawDay();
  let list;
  try {
    list = await ask("toDo");
  } catch (error) {
    return fault(String(error?.message ?? error));
  }
  if (list?.error) return fault(list.error);
  if (!Array.isArray(list?.items)) return fault("The core answered something unexpected.");

  $("fault").hidden = true;
  const rows = $("rows");
  rows.replaceChildren();

  if (list.items.length === 0) {
    $("headline").textContent = "Nothing is waiting on you";
    $("standfirst").textContent = "";
    $("empty").hidden = false;
    return;
  }

  $("empty").hidden = true;
  $("headline").textContent = "What is waiting on you";

  const more =
    list.more_waiting > 0
      ? ` ${list.more_waiting === 1 ? "One older save is" : `${list.more_waiting} older saves are`} waiting too.`
      : "";
  $("standfirst").textContent =
    "What happens to each of these is yours to say: open it, bring it back tomorrow, " +
    `call it done, or leave it for today.${more}`;

  for (const item of list.items) rows.appendChild(row(item));
}

function fault(message) {
  const el = $("fault");
  el.textContent = message;
  el.hidden = false;
}

draw();
