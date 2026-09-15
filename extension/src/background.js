// The service worker: the only place that talks to the core.
//
// MV3 service workers are killed aggressively and restarted on demand, so this
// file holds no durable state. Every wake-up rehydrates the brain by replaying
// the stored op log - which is exactly the operation the whole architecture was
// built around, so what would be a burden elsewhere is a one-liner here.
//
//   IndexedDB  ──replay──>  Brain (WASM)  ──answers──>  popup / content script
//        ^                       │
//        └──────persist──────────┘

import init, {
  Brain,
  captureSavedOp,
  cardReviewedOp,
  conceptReadOp,
  noticeShownOp,
  routineSetOp,
  toneChosenOp,
  watchingAllowedOp,
  suggestionFollowedOp,
  goalSetOp,
  examChosenOp,
  examDroppedOp,
} from "../vendor/brain/brain.js";
import { allOps, putOp, getMeta, setMeta, wipeOps, countOps } from "./lib/db.js";
import { id } from "./lib/ulid.js";

/** Resolves to a brain with every stored op already replayed into it. */
let waking = null;

function wake() {
  if (waking) return waking;

  waking = (async () => {
    await init();

    const brain = new Brain();
    const schema = Brain.schemaVersion();
    const storedSchema = (await getMeta("schema")) ?? schema;

    const ops = await allOps();

    if (ops.length > 0) {
      if (storedSchema !== schema) {
        // Not a dead end any more: the core migrates old ops forward on the way
        // in. Logged because if anything looks wrong afterwards, knowing which
        // steps ran is most of the diagnosis.
        const plan = JSON.parse(Brain.migrationPlan(storedSchema));
        console.info(
          `[constellation] migrating ${ops.length} ops from schema v${storedSchema} to v${schema}:`,
          plan
        );
      }

      // Throws if the stored log is from a *newer* build - guessing at a field
      // this build has never heard of would corrupt it, so refusing is correct.
      brain.load(storedSchema, JSON.stringify(ops));
    }

    await loadContent(brain);

    await setMeta("schema", schema);
    return brain;
  })();

  // A failed wake must not poison every later attempt - clear the cache so the
  // next message tries again rather than inheriting a rejected promise.
  waking.catch(() => {
    waking = null;
  });

  return waking;
}

/**
 * Loads the bundled syllabus into a fresh brain.
 *
 * Content, not user data - it is loaded on every wake and written to nothing
 * (ADR-0021). The extension had no copy at all for a long time and ran on an
 * empty graph as a result: no map, no prerequisites, no deck, no explainer
 * with anything on it, and no scope for a chosen exam. Every one of those
 * looks like a bug in the extension rather than a file nobody shipped.
 *
 * A failure here is logged, not thrown. Capture, review and the whole log
 * work with no syllabus, and refusing to wake because one fetch failed would
 * take a working extension down over a missing map.
 */
async function loadContent(brain) {
  try {
    const url = chrome.runtime.getURL("content/gmat-quant.json");
    const bundle = await (await fetch(url)).text();
    const loaded = JSON.parse(brain.loadContent(bundle));
    console.info(
      `[constellation] syllabus: ${loaded.concepts} concepts, ${loaded.edges} edges, ` +
        `${loaded.cards} cards, ${loaded.exams} exams`
    );
  } catch (error) {
    console.warn("[constellation] the syllabus did not load:", error);
  }
}

/** Appends an op, persists it, and returns the committed form. */
async function record(brain, pendingJson) {
  const committedJson = brain.append(pendingJson);
  const committed = JSON.parse(committedJson);
  await putOp(committed);
  return committed;
}

/** Saves an extracted page or selection. */
async function save(extracted) {
  const brain = await wake();
  const now = Date.now();

  // **Asked before the op is built, because a log is append-only.** The library
  // has matched on content hash since it was written and nothing here could
  // reach it, so the same article saved from a newsletter and again from a
  // search result became two of it - and the second was indistinguishable from
  // a deliberate re-save. A capture cannot be taken back out once written, so
  // the only place to refuse one is before it exists.
  const held = JSON.parse(brain.duplicatesOfHash(extracted.contentHash));
  if (held.length > 0) {
    return { ok: true, already: held[0], capture: held[0].id, words: extracted.words };
  }

  const captureId = id("cap", now);
  const pending = captureSavedOp(
    id("op", now),
    now,
    captureId,
    extracted.url,
    extracted.title,
    extracted.kind,
    extracted.contentHash,
    extracted.words,
    // Absent for anything that is not a video, and for a video whose page did
    // not say. `undefined` reaches the core as `None`, which is the same op it
    // would have written before this field existed. ADR-0066.
    extracted.seconds ?? undefined
  );

  await record(brain, pending);
  await badge(brain);

  return { ok: true, capture: captureId, words: extracted.words };
}

/** Keeps the toolbar badge showing the inbox count. */
async function badge(brain) {
  const today = JSON.parse(brain.today(Date.now()));
  const count = today.inbox_count;
  await chrome.action.setBadgeText({ text: count > 0 ? String(count) : "" });
  await chrome.action.setBadgeBackgroundColor({ color: "#D9963E" });
}

// ---- the companion, speaking first ----
//
// Everything below is what makes this proactive rather than merely responsive,
// and MV3 constrains it hard enough that the shape is not a choice:
//
//   - The worker is killed after ~30s idle. `setTimeout` and `setInterval` do
//     not survive that, so neither can hold a reminder.
//   - `chrome.alarms` is the only timer that does, and it will not fire more
//     often than once every 30 seconds. Fine - a nudge is measured in hours.
//   - Alarm listeners must be registered **synchronously at the top level**.
//     Registering after an `await` misses the event on a cold start, which is
//     most of them.
//
// So: one repeating alarm that asks the core what is due, rather than one alarm
// per reminder. The log already holds the state and the worker rebuilds from it
// on every wake anyway.

/** How long a check-in assumes you have, when nobody said. */
const DEFAULT_MINUTES = 25;

const NUDGE_ALARM = "companion-check";

/** How often to look. Not how often to speak - see `alreadySpokeToday`. */
const LOOK_EVERY_MINUTES = 30;

/** How close to the routine's hour counts as "now". */
const WINDOW_HOURS = 1;

const WEEKDAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"];

/**
 * How far this machine's clock is from UTC, in minutes, positive east.
 *
 * `getTimezoneOffset` returns the opposite sign to everyone's intuition — it is
 * minutes to *add to local time to reach UTC* — so India reports -330 and the
 * core wants +330. Getting this backwards would put someone's best hour eleven
 * hours away from when they actually study, and nothing would fail.
 */
function localOffset() {
  return -new Date().getTimezoneOffset();
}

async function armTheAlarm() {
  await chrome.alarms.create(NUDGE_ALARM, {
    periodInMinutes: LOOK_EVERY_MINUTES,
    delayInMinutes: 1,
  });
}

/**
 * At most one unprompted word per day.
 *
 * Kept in storage rather than the op log on purpose: *which* observations have
 * been made is a fact about the user and lives in the log as `NoticeShown`;
 * "we already pinged today" is delivery mechanics, and putting scheduling
 * exhaust in an append-only log is how that log stops being worth reading.
 */
async function alreadySpokeToday(today) {
  return (await getMeta("lastNudgeDay")) === today;
}

/** Whether now is inside the window the user asked for. */
function insideTheRoutine(routine, when) {
  if (!routine) return false;
  if (!routine.days.includes(WEEKDAYS[when.getDay()])) return false;
  return Math.abs(when.getHours() - routine.hour) <= WINDOW_HOURS;
}

/**
 * Look, and speak only if there is something worth saying.
 *
 * Silence is the common case and it is correct. A companion that finds
 * something to say every single day is one that is making things up.
 */
async function considerSpeaking() {
  const brain = await wake();
  const when = new Date();
  const today = when.toDateString();

  const routine = JSON.parse(brain.routine());
  if (!insideTheRoutine(routine, when)) return;
  if (await alreadySpokeToday(today)) return;

  const check = JSON.parse(brain.checkIn(when.getTime(), routine.minutes, localOffset()));
  const line = check.said ?? check.plan[0]?.said;
  if (!line) return;

  await setMeta("lastNudgeDay", today);

  await chrome.notifications.create(`companion-${Date.now()}`, {
    type: "basic",
    iconUrl: chrome.runtime.getURL("icons/128.png"),
    title: "Constellation",
    message: line,
    silent: true,
    requireInteraction: false,
  });

  // Spent the moment it is shown, not when it is clicked. Someone who reads a
  // notification and swipes it away has still heard it, and a rule that only
  // counts clicks would repeat the same line at them forever.
  if (check.notice) {
    const now = Date.now();
    await record(brain, noticeShownOp(id("op", now), now, check.notice));
  }
}

// Registered at the top level, synchronously. This is the line that has to run
// before any `await` on a cold start, or the alarm that woke the worker is
// missed by the worker it woke.
chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name !== NUDGE_ALARM) return;
  considerSpeaking().catch((error) => console.error("[constellation] nudge", error));
});

// A notification is a sentence, and a sentence is all it has room for. Clicking
// it opens the list the sentence was summarising.
//
// A tab, and only on a click. Nothing here opens one by itself: a notification
// can be swiped away and ignored, and a tab that appears while somebody is in
// the middle of something cannot. ADR-0035 is explicit that the reliable end of
// unasked-for pressure is notifications being turned off, after which none of
// this works at all.
//
// `chrome.tabs.create` needs no `tabs` permission - see known-traps.
chrome.notifications.onClicked.addListener((notificationId) => {
  if (!notificationId.startsWith("companion-")) return;
  chrome.notifications.clear(notificationId);
  chrome.tabs.create({ url: chrome.runtime.getURL("src/fading.html") });
});

// The consented activity signal, and the only one this extension has: Chrome
// telling us the machine went from idle to active. Not what you are running,
// not what you are doing - just that you are here. Gated on the op, so a user
// who never agreed is never observed even though the permission is held.
chrome.idle.onStateChanged.addListener((state) => {
  if (state !== "active") return;

  wake()
    .then((brain) => {
      if (!brain.mayWatch()) return;
      return considerSpeaking();
    })
    .catch((error) => console.error("[constellation] idle", error));
});

// ---- messages ----

const handlers = {
  async today() {
    const brain = await wake();
    return JSON.parse(brain.today(Date.now()));
  },

  async inbox() {
    const brain = await wake();
    return JSON.parse(brain.inbox());
  },

  async mapNodes() {
    const brain = await wake();
    return JSON.parse(brain.mapNodes(Date.now()));
  },

  /**
   * What is slipping, worst first.
   *
   * The core has answered this since `forgetting` reached the boundary and no
   * surface ever asked. It is the honest version of a nudge: not a streak that
   * grows more frightening on a morning when nothing changed, but a list of
   * things the reader actually knew and is actually losing, each with the
   * recall the curve gives it. ADR-0035 - escalation is of specificity.
   */
  async fading() {
    const brain = await wake();
    return JSON.parse(brain.forgetting(Date.now()));
  },

  /**
   * Every exam the bundled syllabus knows, and where the reader stands.
   *
   * The choice is an op, so an exam picked on a phone is already here by the
   * time this is asked - and one picked here reaches the phone the same way.
   * Neither surface owns it.
   */
  async exams() {
    const brain = await wake();
    return JSON.parse(brain.exams());
  },

  /**
   * Puts exams in scope, and takes out anything deselected.
   *
   * `wanted` is the whole answer, not a delta: a picker sends what is ticked
   * when the reader is done, and the difference against what was already
   * chosen is worked out here rather than in the popup.
   */
  async chooseExams({ wanted }) {
    const brain = await wake();
    const now = Date.now();
    const already = JSON.parse(brain.exams())
      .filter((exam) => exam.chosen)
      .map((exam) => exam.id);

    for (const exam of wanted) {
      if (!already.includes(exam)) {
        await record(brain, examChosenOp(id("op", now), now, exam));
      }
    }
    for (const exam of already) {
      if (!wanted.includes(exam)) {
        await record(brain, examDroppedOp(id("op", now), now, exam));
      }
    }

    return { ok: true };
  },

  async save({ extracted }) {
    return save(extracted);
  },

  async triage({ capture, state }) {
    const brain = await wake();
    const now = Date.now();
    const pending = JSON.stringify({
      id: id("op", now),
      at: now,
      kind: { op: "capture_triaged", capture, state },
    });
    await record(brain, pending);
    await badge(brain);
    return { ok: true };
  },

  /**
   * The review queue, whole.
   *
   * One call for the entire session rather than one per card. The worker is
   * killed after thirty idle seconds, and a queue fetched card by card is a
   * queue that stops working halfway through a session.
   */
  async dueCards() {
    const brain = await wake();
    return JSON.parse(brain.dueCards(Date.now()));
  },

  /**
   * Records one answer.
   *
   * Appended and persisted the moment it is given, so closing the popup
   * mid-session loses nothing. There is no session object to lose - which is
   * the whole point of an append-only log.
   */
  async grade({ card, grade, tookMs }) {
    const brain = await wake();
    const now = Date.now();
    await record(brain, cardReviewedOp(id("op", now), now, card, grade, tookMs));
    return { ok: true };
  },

  /**
   * One workings page, and the star it lights.
   *
   * Opening a page is an explicit act, so it records one - that is what makes
   * this surface load-bearing rather than decorative: an evening spent reading
   * about zippers leaves the map different in the morning. Nothing about the
   * page's *content* is stored; the op says only that this concept was read
   * about, which is the shallowest touch there is.
   *
   * Only when the concept is unlit. A deeper touch is never demoted, so a
   * second `Seen` could not change an answer - it would be noise in the one
   * file that can never be rebuilt.
   */
  async workings({ concept }) {
    const brain = await wake();
    const now = Date.now();

    const page = JSON.parse(brain.workings(concept, now));
    if (page.state !== "unlit") return { ...page, lit: false };

    await record(brain, conceptReadOp(id("op", now), now, concept));

    // Re-asked rather than patched: the temperature of the subject is the
    // core's answer to give, and a hand-edited copy here is how two surfaces
    // start disagreeing about what a reader knows.
    return { ...JSON.parse(brain.workings(concept, now)), lit: true };
  },

  /**
   * The companion: one thing worth saying, and what to do with the time.
   *
   * Reads only. Showing a notice is what spends it, and that is a separate
   * command, because a check-in that recorded on being *asked* would burn every
   * observation the first time anything polled it.
   */
  async checkIn({ minutes, utcOffsetMinutes }) {
    const brain = await wake();
    return JSON.parse(
      brain.checkIn(Date.now(), minutes ?? DEFAULT_MINUTES, utcOffsetMinutes ?? localOffset())
    );
  },

  /**
   * Records that the user took a suggestion.
   *
   * The only feedback signal in the system, and it is not a question. What
   * someone clicks cannot be answered dishonestly, and it is what lets the plan
   * stop leading with the kind of thing this person never picks.
   */
  async suggestionFollowed({ kind }) {
    const brain = await wake();
    const now = Date.now();
    await record(brain, suggestionFollowedOp(id("op", now), now, kind));
    return { ok: true };
  },

  /**
   * Everything the tuning screen needs, in one call.
   *
   * Three questions the app asks out loud and decides none of: how it should
   * talk, when it may speak, and whether it may notice you are free.
   */
  async routine() {
    const brain = await wake();
    const check = JSON.parse(brain.checkIn(Date.now(), DEFAULT_MINUTES, localOffset()));
    return {
      ...JSON.parse(brain.routine()),
      tone: check.tone,
      watching: brain.mayWatch(),
    };
  },

  /** Records that a notice was actually put in front of the user. */
  async noticeHeard({ notice }) {
    const brain = await wake();
    const now = Date.now();
    await record(brain, noticeShownOp(id("op", now), now, notice));
    return { ok: true };
  },

  async setTone({ tone }) {
    const brain = await wake();
    const now = Date.now();
    await record(brain, toneChosenOp(id("op", now), now, tone));
    return { ok: true };
  },

  async setRoutine({ days, hour, minutes }) {
    const brain = await wake();
    const now = Date.now();
    await record(brain, routineSetOp(id("op", now), now, days, hour, minutes));
    // A routine is the whole of the companion's right to speak first, so the
    // alarm only becomes worth having once there is one.
    await armTheAlarm();
    return { ok: true };
  },

  async setGoal({ exam, target }) {
    const brain = await wake();
    const now = Date.now();
    await record(brain, goalSetOp(id("op", now), now, exam, target));
    return { ok: true };
  },

  /**
   * Records the user's answer about activity signals.
   *
   * Chrome's own permission prompt is not enough on its own: the manifest
   * permission says the API *can* be called, and this op says the user agreed
   * that it should be. Rule 4 of AGENTS.md is about consent, not capability,
   * and only one of those two things is auditable a year later.
   */
  async setWatching({ granted }) {
    const brain = await wake();
    const now = Date.now();
    await record(brain, watchingAllowedOp(id("op", now), now, granted));
    return { ok: true };
  },

  /**
   * The whole log, as a file the user can keep.
   *
   * Returned as a string rather than downloaded from here: a service worker has
   * no DOM, `URL.createObjectURL` does not exist in one, and the `downloads`
   * permission would be a third broad permission asked for one button. The
   * popup is an extension page with a real DOM, so it makes the blob and the
   * link itself. See the runbook.
   */
  async exportArchive() {
    const brain = await wake();
    return { archive: brain.export(Date.now()), ops: brain.opCount() };
  },

  /**
   * Merges an archive back in.
   *
   * Persists exactly the ops the core says were new. Writing the whole log back
   * would rewrite rows that never changed, and on a large log that is the
   * difference between an import that feels instant and one that appears to
   * hang.
   */
  async importArchive({ text }) {
    const brain = await wake();
    const outcome = JSON.parse(brain.import(text));

    for (const op of outcome.ops) await putOp(op);
    await badge(brain);

    return {
      added: outcome.added,
      alreadyHad: outcome.already_had,
      fromSchema: outcome.from_schema,
      exportedAt: outcome.exported_at,
    };
  },

  async diagnostics() {
    const brain = await wake();
    return {
      schema: Brain.schemaVersion(),
      opsInMemory: brain.opCount(),
      opsStored: await countOps(),
      head: Number(brain.head()),
    };
  },

  // Only for the schema-mismatch dead end above. Nothing else may call this:
  // the op log is the one thing in the system that cannot be rebuilt.
  async resetEverything() {
    await wipeOps();
    waking = null;
    return { ok: true };
  },
};

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  const handler = handlers[message?.cmd];

  if (!handler) {
    sendResponse({ error: `unknown command ${message?.cmd}` });
    return false;
  }

  handler(message)
    .then((result) => sendResponse(result))
    .catch((error) => {
      console.error("[constellation]", message.cmd, error);
      sendResponse({ error: String(error?.message ?? error) });
    });

  // Keeps the message channel open for the async reply above. Returning
  // anything falsy here closes it and the popup silently receives undefined.
  return true;
});

// ---- entry points ----

chrome.runtime.onInstalled.addListener(() => {
  // Idempotent: `create` on an existing alarm replaces it, so a reinstall or an
  // update does not end up with two.
  armTheAlarm().catch((error) => console.error("[constellation] alarm", error));

  chrome.contextMenus.create({
    id: "save-selection",
    title: "Send selection to brain",
    contexts: ["selection"],
  });
  chrome.contextMenus.create({
    id: "save-page",
    title: "Save this page",
    contexts: ["page"],
  });
});

chrome.contextMenus.onClicked.addListener(async (info, tab) => {
  if (!tab?.id) return;
  await chrome.tabs.sendMessage(tab.id, {
    cmd: info.menuItemId === "save-selection" ? "captureSelection" : "capturePage",
  });
});

chrome.commands.onCommand.addListener(async (command) => {
  if (command !== "save-page") return;
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (tab?.id) await chrome.tabs.sendMessage(tab.id, { cmd: "capturePage" });
});
