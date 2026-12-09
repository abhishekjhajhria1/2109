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
  conceptReadOp,
  noticeShownOp,
  routineSetOp,
  toneChosenOp,
  watchingAllowedOp,
  driftingAllowedOp,
  suggestionFollowedOp,
  goalSetOp,
  examChosenOp,
  examDroppedOp,
  reminderSetOp,
  reminderClearedOp,
  captureTriagedOp,
  taskDoneOp,
  linkPublic,
  linkFind,
  linkCheckedDigits,
  aiProviders,
  aiCheck,
  aiCallMadeOp,
  highlightAddedOp,
  featureEnabledOp,
} from "../vendor/brain/brain.js";
import { allOps, putOp, getMeta, setMeta, wipeOps, countOps } from "./lib/db.js";
import * as ai from "./lib/ai.js";
import { id } from "./lib/ulid.js";
import * as drift from "./lib/drift.js";

/** Resolves to a brain with every stored op already replayed into it. */
let waking = null;
/** The brain `waking` resolved to, so a brain let go can tell whether it is the one cached. */
let awake = null;

/**
 * Brains let go after a write did not reach the disk (`letGo`). Each may hold
 * an op the disk does not, so none of them may record anything more.
 */
const lost = new WeakSet();

/** What a write on a brain that was let go says, after "Could not save that:". */
class BrainLost extends Error {
  constructor() {
    super("a save just before this one failed, so this was not kept. Try again.");
  }
}

/**
 * Lets a brain go, because a write it made did not reach the disk.
 *
 * **Dead, not only forgotten.** Dropping the cached brain alone left it
 * working for every handler already holding it - a save between two writes,
 * a review, a highlight - while the next wake made a second brain from the
 * disk. Two brains give out the same positions, and the disk is keyed by
 * position, so one op at a taken position replaced the other: the overwrite
 * that once ate this log. So the brain is marked, every write asks `alive`
 * first, and the next wake replays the disk.
 */
function letGo(brain) {
  lost.add(brain);
  if (awake === brain) {
    awake = null;
    waking = null;
  }
}

/** Throws when this brain was let go: it may record nothing more. */
function alive(brain) {
  if (lost.has(brain)) throw new BrainLost();
}

function wake() {
  if (waking) return waking;

  const woken = (async () => {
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
  waking = woken;

  woken.then(
    (brain) => {
      if (waking === woken) awake = brain;
    },
    // A failed wake must not poison every later attempt - clear the cache so
    // the next message tries again rather than inheriting a rejected promise.
    () => {
      if (waking === woken) waking = null;
    }
  );

  return woken;
}

/**
 * What each exam is called, from the bundle (ADR-0041).
 *
 * The one thing about content the core deliberately does not keep: it drops
 * `exams[].name` and `blurb`, because they are display and nothing it decides
 * turns on them (`content/README.md`, "one file, two readers"). So the surface
 * reads them, here, once per wake.
 */
let examNames = {};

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
    examNames = Object.fromEntries(
      (JSON.parse(bundle).exams ?? []).map((exam) => [exam.id, exam.name ?? exam.id])
    );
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
  alive(brain);
  const committed = JSON.parse(brain.append(pendingJson));
  await keepOps(brain, [committed]);
  return committed;
}

/**
 * Writes running now, each settled once every op it was given is on disk or
 * its brain is let go. A reach waits for them before it moves a cursor
 * (`writesSettled`).
 */
const writes = new Set();

/**
 * Writes ops this brain has just committed, in order.
 *
 * A brain let go meanwhile writes nothing more. A write that fails lets this
 * brain go too: it now holds an op the disk does not, and the next position
 * it gave out, or the next exchange it answered, would be built on that op.
 *
 * **Counted in `writes` from the moment it is called**, in the same turn as
 * the core call that committed the ops, so nothing can seal those ops into a
 * call before the write that keeps them is known about.
 */
function keepOps(brain, ops) {
  const work = (async () => {
    try {
      for (const op of ops) {
        alive(brain);
        await putOp(op);
      }
    } catch (error) {
      letGo(brain);
      throw error;
    }
  })();
  writes.add(work);
  const settle = () => writes.delete(work);
  work.then(settle, settle);
  return work;
}

/**
 * Waits until every write running now has settled, kept or failed. A call
 * seals a page of the ops the brain holds past the cursor, and one of them
 * may still be being written when the answer comes - and can yet fail - so a
 * reach waits here, then asks `alive`, before it moves its cursor past what
 * it sent.
 */
const writesSettled = () => Promise.allSettled([...writes]);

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

  // **Filed against the syllabus** (ADR-0090). The core reads the title and
  // the text against every concept's name and answers one `ConceptTouched`
  // per concept the page speaks of - at most six, strongest first, often none.
  // The text is read and not kept; only which concepts it named is. So a page
  // about Bayes is found from Bayes, and the star it names is lit as seen.
  // A filing that fails leaves the save exactly as it was, which is why it is
  // caught here rather than failing the button.
  try {
    const filed = JSON.parse(
      brain.captureTouchedOps(
        id("op", now),
        now,
        captureId,
        `${extracted.title}\n${extracted.text ?? ""}`
      )
    );
    for (const op of filed) await record(brain, JSON.stringify(op));
  } catch (error) {
    console.warn("[constellation] the save was kept and not filed:", error);
  }
  await badge();

  // Hand it to the phone while it is still open, if one is paired. Deliberately
  // not awaited: the save is finished either way, and a phone that is asleep
  // must never be able to slow down the button that saved the page.
  reachPhone().catch((error) => console.error("[constellation] phone", error));

  // **The core's reading time, not the page's arithmetic.** The toast used to
  // divide the word count by 220 itself - a second answer to a question the
  // core already answers for the library, and the two would have disagreed
  // the day the rate changed in one place. `null` for a thing with no length.
  const kept = JSON.parse(brain.inbox()).find((item) => item.id === captureId);
  return { ok: true, capture: captureId, words: extracted.words, minutes: kept?.minutes ?? null };
}

/**
 * Keeps the toolbar icon **free of a count**.
 *
 * It showed the unread count, in amber, until 23 Sep 2026 - which is the one
 * thing the product refuses by name on every surface: "a badge count on the
 * icon - anxiety with no information in it" (the `taste` skill, and
 * `WHAT-WE-ARE-BUILDING.md` Part 1). A number on the toolbar is looked at every
 * time the browser is, and an inbox counting up there is a chore somebody was
 * handed. What is waiting is one click away, in the popup, where the reader
 * went to ask.
 *
 * Still called after every write, so a browser that once drew a count from an
 * older build clears it on the first save.
 */
async function badge() {
  await chrome.action.setBadgeText({ text: "" });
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

  // A Notice first: an observation with evidence outranks a list. Then the
  // day's list, which shares this one word rather than buying a second
  // (ADR-0068) - and only whole, because the core's sentence counts every row
  // and a reader who set some aside today should not hear them counted. Then
  // the plan's first step, as it always was.
  const list = check.said ? null : await waitingOnYou(brain, when.getTime());
  const whole = list && list.hidden === 0 ? list.said : null;
  const line = check.said ?? whole ?? check.plan[0]?.said;
  if (!line) return;

  await setMeta("lastNudgeDay", today);

  await chrome.notifications.create(`companion-${Date.now()}`, {
    type: "basic",
    iconUrl: chrome.runtime.getURL("icons/128.png"),
    title: "Saekhi",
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

// ---- reminders ----
//
// A reminder is an intent in the log (`ReminderSet`, ADR-0066). Everything below
// is delivery, and delivery is not learning: which reminders have already been
// shown lives in storage beside `lastNudgeDay`, for the reason written there.
//
// One alarm per reminder rather than one sweep, because a reminder for three
// o'clock that arrives at three twenty-nine is a reminder that was wrong. The
// companion's half is the opposite case - a nudge is measured in hours - which
// is why it keeps its single repeating alarm.

// ---- the button on the page (ADR-0079) ----
//
// On by default. A control nobody can find is the problem this exists to fix,
// and shipping it off by default would reproduce that problem exactly - which
// is the same argument the ladder makes about volunteering a feature.
//
// Two escapes, because on-by-default is only defensible with them: one site,
// or everywhere. Both are kept here rather than in the log; see `pillSet`.

async function pillState(url) {
  const held = (await getMeta("pill")) ?? {};
  const hidden = held.hidden ?? [];

  let host = "";
  try {
    host = url ? new URL(url).hostname : "";
  } catch {
    // A page with an address this cannot parse gets the button anyway. The
    // alternative is a control that vanishes on exactly the odd pages where
    // the reader is most likely to wonder where it went.
  }

  return {
    // `!== false` rather than `=== true`: a reader who has never touched this
    // has no stored value, and the default is on.
    on: held.on !== false,
    hidden,
    here: host !== "" && hidden.includes(host),
    host,
  };
}

const REMINDER_PREFIX = "reminder-";

/** The alarm name for a capture, and the capture id back out of one. */
const alarmFor = (capture) => `${REMINDER_PREFIX}${capture}`;
const captureOf = (name) => name.slice(REMINDER_PREFIX.length);

/**
 * Arms every reminder still in the future.
 *
 * Alarms survive a worker being killed and a browser restart, but not a
 * reinstall, and nothing guarantees one was ever created on the device where an
 * op arrived - a reminder set on a phone reaches here by sync, with no alarm
 * attached. The log is the truth, so this rebuilds from it.
 *
 * `alarms.create` replaces an alarm of the same name, so calling this twice is
 * the same as calling it once.
 */
async function armReminders(brain) {
  const now = Date.now();
  const items = JSON.parse(brain.library());

  for (const item of [...items.inbox, ...items.later]) {
    // A reminder already in the past is not scheduled. It is *due*, which the
    // library shows; an alarm for a time that has gone would fire immediately
    // and turn every restart into a pile of notifications.
    if (item.remind_at && item.remind_at > now) {
      await chrome.alarms.create(alarmFor(item.id), { when: item.remind_at });
    }
  }
}

/**
 * Says the one thing a reminder has to say, once.
 *
 * Guarded on the exact instant it was set for, so moving a reminder makes it
 * sayable again and a browser restart does not repeat one already delivered.
 */
async function deliverReminder(capture) {
  const brain = await wake();
  const items = JSON.parse(brain.library());
  const item = [...items.inbox, ...items.later].find((row) => row.id === capture);

  // Cleared, archived, or never here. Nothing to say and nothing wrong.
  if (!item?.remind_at) return;

  const already = await getMeta("remindersShown");
  const seen = already ?? {};
  if (seen[capture] === item.remind_at) return;

  await setMeta("remindersShown", { ...seen, [capture]: item.remind_at });

  // Named for the capture, so a click knows what to open - and so a second
  // delivery of the same reminder replaces the first rather than stacking.
  await chrome.notifications.create(alarmFor(capture), {
    type: "basic",
    iconUrl: chrome.runtime.getURL("icons/128.png"),
    title: "You asked to come back to this",
    message: item.title,
    silent: true,
    requireInteraction: false,
  });
}

// Registered at the top level, synchronously. This is the line that has to run
// before any `await` on a cold start, or the alarm that woke the worker is
// missed by the worker it woke.
chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === NUDGE_ALARM) {
    considerSpeaking().catch((error) => console.error("[constellation] nudge", error));
    return;
  }
  if (alarm.name === REACH_ALARM) {
    reachPhone().catch((error) => console.error("[constellation] phone", error));
    return;
  }
  if (alarm.name === DRIFT_ALARM) {
    lookSoon();
    return;
  }
  if (alarm.name.startsWith(REMINDER_PREFIX)) {
    deliverReminder(captureOf(alarm.name)).catch((error) =>
      console.error("[constellation] reminder", error),
    );
  }
});

// A notification is a sentence, and a sentence is all it has room for. Clicking
// the companion's opens the list the sentence was summarising - what is waiting
// on the reader today, fading included (ADR-0068). Clicking a reminder opens the
// thing the reader asked to come back to.
//
// A tab, and only on a click. Nothing here opens one by itself: a notification
// can be swiped away and ignored, and a tab that appears while somebody is in
// the middle of something cannot. ADR-0035 is explicit that the reliable end of
// unasked-for pressure is notifications being turned off, after which none of
// this works at all.
//
// `chrome.tabs.create` needs no `tabs` permission - see known-traps.
chrome.notifications.onClicked.addListener((notificationId) => {
  if (notificationId.startsWith("companion-")) {
    chrome.notifications.clear(notificationId);
    chrome.tabs.create({ url: chrome.runtime.getURL("src/todo.html") });
    return;
  }
  if (notificationId.startsWith(REMINDER_PREFIX)) {
    chrome.notifications.clear(notificationId);
    openCapture(captureOf(notificationId)).catch((error) =>
      console.error("[constellation] reminder click", error),
    );
    return;
  }
  // A drift notice leads with what is slipping, so a click opens what is.
  if (notificationId.startsWith("drift-")) {
    chrome.notifications.clear(notificationId);
    chrome.tabs.create({ url: chrome.runtime.getURL("src/fading.html") });
  }
});

/** Opens a saved thing where it lives. Nothing, if it has no address. */
async function openCapture(capture) {
  const brain = await wake();
  const items = JSON.parse(brain.library());
  const item = [...items.inbox, ...items.later, ...items.archived].find((row) => row.id === capture);
  if (item?.url) await chrome.tabs.create({ url: item.url });
}

// ---- what is waiting on you (ADR-0068) ----
//
// The list is the core's: what is on it, its order and its words. The one
// thing kept here is not a decision about anything - which rows the reader set
// aside for today, on this device - and it lives beside `lastNudgeDay` for the
// reason written there.

/**
 * A row's identity for "not today". One per capture, one per task (ADR-0103),
 * one for each count row.
 */
function rowKey(item) {
  if (item.capture) return `${item.kind}:${item.capture}`;
  if (item.task) return `${item.kind}:${item.task}`;
  return item.kind;
}

/** What was set aside today. Empty once the day has turned, with nothing to clean up. */
async function setAside(today = new Date().toDateString()) {
  const kept = await getMeta("notToday");
  return new Set(kept?.day === today ? kept.keys : []);
}

/** The core's list, with each row's key and without what was set aside today. */
async function waitingOnYou(brain, nowMs) {
  const list = JSON.parse(brain.toDo(nowMs, localOffset()));
  const aside = await setAside();
  const items = list.items
    .map((item) => ({ ...item, key: rowKey(item) }))
    .filter((item) => !aside.has(item.key));
  return { ...list, items, hidden: list.items.length - items.length };
}

// The consented activity signal, and the only one this extension has: Chrome
// telling us the machine went from idle to active. Not what you are running,
// not what you are doing - just that you are here. Gated on the op, so a user
// who never agreed is never observed even though the permission is held.
chrome.idle.onStateChanged.addListener((state) => {
  // A drift's sitting ends on idle or lock and may resume on active. Asked
  // first, and gated on its own grant inside - not on watching (ADR-0099).
  lookSoon();
  if (state !== "active") return;

  wake()
    .then((brain) => {
      if (!brain.mayWatch()) return;
      return considerSpeaking();
    })
    .catch((error) => console.error("[constellation] idle", error));
});

// ---- noticing a drift (ADR-0099) ----
//
// The reader names the places they drift to and how long is too long; the
// core holds that as `DriftingAllowed` and answers two questions - may this
// host be timed at all, and what to say once it has been long enough. What
// lives here is a clock for one sitting and the looking itself.
//
// **The core is asked before anything is kept.** A front tab whose host the
// core says no to is `null` from the first line of `lookForDrift` on: it is
// never stored, never compared again, never counted (I-75). And nothing about
// a sitting is ever an op - it lives under `drift` in this browser's storage
// until the sitting ends.

const DRIFT_ALARM = "drift";

/** The host in front, if the browser is in front and the machine is in use. */
async function hostInFront() {
  const idle = await chrome.idle.queryState(120);
  if (idle !== "active") return null;
  const window = await chrome.windows.getLastFocused().catch(() => null);
  if (!window?.focused) return null;
  const [tab] = await chrome.tabs.query({ active: true, windowId: window.id });
  return drift.hostOf(tab?.url);
}

/** One look: time the sitting if the reader's own place is in front, and speak once. */
async function lookForDrift() {
  const brain = await wake();
  const setting = JSON.parse(brain.drifting());
  if (!setting.granted) {
    // Withdrawn, or never allowed: forget the sitting and stop looking.
    await setMeta("drift", null);
    await chrome.alarms.clear(DRIFT_ALARM);
    return;
  }
  const host = await hostInFront();
  const place = host && brain.mayNoticeDrift(host) ? host : null;
  const now = Date.now();
  const sitting = drift.observe(await getMeta("drift"), place, now);
  await setMeta("drift", drift.running(sitting) ? sitting : null);
  if (!place || sitting.spoke) return;

  const notice = JSON.parse(brain.driftNotice(place, drift.minutes(sitting), now));
  if (!notice) return;
  const day = new Date(now).toDateString();
  const said = await getMeta("driftSaid");
  if (!drift.roomToday(said, day)) return;

  // Spent when shown, as the companion's word is: somebody who reads it and
  // swipes it away has heard it, and hearing it again this sitting is nagging.
  await setMeta("drift", { ...sitting, spoke: true });
  await setMeta("driftSaid", drift.spent(said, day));
  await chrome.notifications.create(`drift-${now}`, {
    type: "basic",
    iconUrl: chrome.runtime.getURL("icons/128.png"),
    title: "Saekhi",
    message: notice.said,
    silent: true,
    requireInteraction: false,
  });
}

/** Keeps the looking going while the reader has it on, and stops it when not. */
async function armDrift(brain) {
  if (JSON.parse(brain.drifting()).granted) {
    await chrome.alarms.create(DRIFT_ALARM, { periodInMinutes: 1, delayInMinutes: 1 });
  } else {
    await chrome.alarms.clear(DRIFT_ALARM);
  }
}

const lookSoon = () =>
  lookForDrift().catch((error) => console.error("[constellation] drift", error));

// Registered at the top level, as every listener here must be. Each one is a
// moment the front tab may have changed; each only looks, and `lookForDrift`
// stops at its first line for a reader who never allowed it.
chrome.tabs.onActivated.addListener(lookSoon);
chrome.tabs.onUpdated.addListener((_, change) => {
  if (change.url) lookSoon();
});
chrome.windows.onFocusChanged.addListener(lookSoon);
// Idle and lock end a sitting; that look is made from the one idle listener
// below, so an idle change is heard once.

// ---- the phone on the same network (ADR-0069) ----
//
// The phone listens and this calls it. Everything that has to be right - the
// code, the pairing arithmetic, the sealing, which ops to send and which to
// leave out - is in the core. What lives here is a socket, two cursors and a
// key.
//
// **A phone that is not open is not an error.** It is the ordinary case: the
// app has to be in front of the reader for the phone to answer at all. Nothing
// is lost by failing, because neither cursor moves until the phone has
// answered.
//
// **Link v2 (ADR-0190).** Each call carries the schema this build speaks, and
// the phone's answer opens only with the ticket of the call it answers, so a
// replayed answer moves nothing. The ticket holds no secret; it lives only as
// long as one round.

/** How many ops cross in one call. */
const PAGE = 200;

/** Where the phone's listener answers. A phone older than v2 has none of it. */
const LINK = "/link/v2";

/**
 * What this browser says when the phone has no `/link/v2` (404) or says it
 * wants a newer link than the one asked for (426): the phone's Saekhi predates
 * this browser's, and only updating it there can help.
 */
const UPDATE_THE_PHONE =
  "Update Saekhi on the phone. Its version cannot talk to this browser yet.";

/**
 * The word for what the browser paired with. The listener says its kind since
 * v2; a pairing from before that was a phone, the only thing that listened.
 */
const deviceWord = (kind) => (kind === "tablet" || kind === "laptop" ? kind : "phone");

/**
 * The phone answered, and said no. Kept apart from a `fetch` that never
 * connected, which is the ordinary case of a phone that is not open: this one
 * was reached, so telling the reader to open the app would be wrong.
 */
class Refused extends Error {}

/** How often to try the phone while one is paired. */
const REACH_EVERY_MINUTES = 15;
const REACH_ALARM = "phone-reach";

/** Fresh bytes as hex, from the browser's own CSPRNG - the core has none (ADR-0005). */
function randomHex(bytes) {
  const out = new Uint8Array(bytes);
  crypto.getRandomValues(out);
  return [...out].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

/** What this browser is called on the phone's screen. A name, never a fingerprint. */
function browserName() {
  // `globalThis`, because a worker always has a navigator and the test
  // harness on an older Node has none: a missing one is no brand, not a crash.
  const brands = globalThis.navigator?.userAgentData?.brands ?? [];
  const brand = brands.find((entry) => !/not.a.brand/i.test(entry.brand))?.brand;
  return brand ? `${brand} on this computer` : "A browser";
}

/**
 * This browser's key, and the phone it has pinned.
 *
 * In storage beside `lastNudgeDay`, and never in the op log: the log is
 * exported and merged onto other devices, and a secret in it would be a secret
 * in every backup. The key is made once, here, and never leaves.
 */
async function linkState() {
  const held = await getMeta("link");
  if (held?.secret) return held;
  const fresh = { secret: randomHex(32), phone: null };
  await setMeta("link", fresh);
  return fresh;
}

const saveLink = (state) => setMeta("link", state);

/** The last change to the link state, so the next one starts after it. */
let linkChanging = Promise.resolve();

/**
 * Changes the link state in one step: `change` gets what is stored now and
 * answers what to store, or null to store nothing. Answers what it stored.
 *
 * **One change at a time.** A reach writes its cursors while the reader may
 * be forgetting the phone or pairing another, and a write built from what was
 * read before the other one landed undoes it: a forgotten phone came back,
 * and was dialled again on the next save. Every write to the link state goes
 * through here, so each one starts from what the last one left.
 */
function changeLink(change) {
  const done = linkChanging.then(async () => {
    const next = change(await linkState());
    if (next) await saveLink(next);
    return next;
  });
  // The chain goes on after a failed change; the caller still hears of it.
  linkChanging = done.catch(() => {});
  return done;
}

/**
 * One request to the phone, at `/link/v2/<step>`. Throws when it is not open,
 * which is not a failure, and throws `Refused` when it answered with a no.
 */
async function toPhone(where, step, body, from) {
  const response = await fetch(`http://${where.host}:${where.port}${LINK}/${step}`, {
    method: "POST",
    headers: { "content-type": "text/plain", "x-link-from": from },
    body,
  });
  if (!response.ok) throw new Refused(await refusal(response, step, where));
  return response.text();
}

/**
 * What to tell the reader when the phone said no, worded here for a browser.
 *
 * **Never the phone's own body.** Its sentences are written for whichever
 * device calls it, so "this device" reads as the browser; and a 400 or a 5xx
 * carries whatever went wrong inside the app, which can be a Dart exception's
 * text. Each answer the listener gives (`_handle` in `app/lib/core/link.dart`)
 * is worded here as what the reader can do, and any other status is said as
 * the bare number.
 *
 * - A 404 or 426 is a phone too old to know what was asked.
 * - A 403 to an exchange means the phone does not have this browser paired,
 *   for one of two reasons with two remedies: the reader has not tapped They
 *   match there yet, or the phone forgot this browser. Only the reader knows
 *   which, so both are said.
 * - A 403 to a reveal means another device said hello between this browser's
 *   hello and its reveal, so the phone is pairing with that one instead.
 * - A 423 is a phone not showing its code, which pairing needs.
 * - A 408 is a phone that stopped waiting for this browser's call to arrive.
 * - A 503 is a phone that could not take the call just then: Saekhi left the
 *   screen, it is taking other calls, it could not save what came, or it is
 *   starting its core again after a panic. Its body says which, in words for
 *   its own screen; one plain sentence here covers them all but a full disk,
 *   which only the reader can fix and the phone's own screen does not
 *   mention.
 */
async function refusal(response, step, where) {
  const status = response.status;
  // Read, so the connection is not held open by a body nobody reads. Only a
  // fixed sentence of the app's own is ever matched in it; nothing in it is
  // shown.
  const body = await response.text().catch(() => "");
  if (status === 404 || status === 426) return UPDATE_THE_PHONE;
  const device = deviceWord(where.kind);
  if (status === 403 && step === "exchange") {
    return (
      `The ${device} does not have this browser paired. If you have not tapped ` +
      `They match on it, do that there. If it forgot this browser, tap ` +
      `Forget this ${device} here and pair again.`
    );
  }
  if (status === 403 && step === "reveal") {
    return `Another device asked the ${device} at the same moment. Nothing was paired. Try again.`;
  }
  if (status === 423) {
    return (
      `The ${device} is not showing its code. On it, open You, then Your devices, ` +
      `and tap Show my code.`
    );
  }
  if (status === 408) return `The ${device} gave up waiting for what this browser sent. Try again.`;
  // The phone's fixed answer when its disk is full (`LinkListener._full`):
  // its own screen says nothing about a call it was not looking at, and this
  // browser asks again every quarter hour, so the reader is told here. Said
  // for a pairing step too, where nothing was being kept, so it names only
  // the space.
  if (status === 503 && body.startsWith("this device is out of space")) {
    return `The ${device} is out of space. Free some space on it, then try again.`;
  }
  if (status === 503) return `The ${device} could not answer just now. Try again in a moment.`;
  return `The ${device} answered ${status}.`;
}

/**
 * Whether a failed exchange reached the phone at all. A `Refused` is the
 * phone's no; a thrown string is the core refusing what came back (an answer
 * that did not open, ops from a newer Saekhi). Anything else - `fetch` failing
 * to connect - is a phone that is not open, or not on this network.
 */
const reachedButRefused = (error) => error instanceof Refused || typeof error === "string";

async function armTheReach() {
  await chrome.alarms.create(REACH_ALARM, {
    periodInMinutes: REACH_EVERY_MINUTES,
    delayInMinutes: 1,
  });
}

/** The reach running now, which a second caller shares. */
let reaching = null;
/** Somebody asked for a reach while one ran: run once more after it. */
let reachAgain = false;

/**
 * Calls the paired phone until neither side has more to send.
 *
 * Both cursors move only on an answer, so an exchange cut off half way costs
 * nothing but the round it was in - the next one resumes where it stopped.
 *
 * `say` is the core's sentence for what is waiting on an update - this
 * browser's changes held because the phone's Saekhi is older, or the phone's
 * because it is newer - and is empty when nothing is held. It is kept with the
 * phone, so the popup shows it beside the phone's name until an exchange says
 * otherwise.
 *
 * **One reach at a time.** A save, a highlight, the alarm and the popup's
 * button all call this, often together. Two reaches running at once each
 * carry their own cursors and each save them, so whichever saves last wins,
 * and a write that failed in one is covered over by the other. A second
 * caller gets the reach already running instead, and the reach runs once more
 * after it, because what was saved while it ran may have missed its page.
 */
function reachPhone() {
  if (reaching) {
    reachAgain = true;
    return reaching;
  }
  reaching = (async () => {
    try {
      let result = await reachOnce();
      // Only after a reach that got through: one that did not would fail the
      // same way again now, and the next alarm or save tries anyway.
      while (reachAgain && result.reached) {
        reachAgain = false;
        const next = await reachOnce();
        result = { ...next, sent: result.sent + (next.sent ?? 0), took: result.took + (next.took ?? 0) };
      }
      return result;
    } finally {
      reaching = null;
      reachAgain = false;
    }
  })();
  return reaching;
}

/**
 * Whether the phone paired now is the one a reach started with: the same key,
 * pinned by the same They match.
 *
 * **The key alone is not enough.** The reader can forget the phone and pair
 * the same one again while a reach waits on it, and the new pairing starts its
 * cursors at nothing; a reach that checked only the key wrote the old run's
 * cursors onto the new pin. A phone pinned before `pairing` existed has none,
 * and counts as one pairing.
 */
const stillPaired = (state, phone) =>
  Boolean(state.phone) &&
  state.phone.public === phone.public &&
  (state.phone.pairing ?? null) === (phone.pairing ?? null);

/**
 * Runs a call that may change this brain, on a brain still alive, and lets it
 * go if the call threw after changing it. The core can take part of a batch
 * and then refuse the rest; what it took is in memory, with no list of it to
 * write to disk.
 */
function changing(brain, call) {
  alive(brain);
  const before = brain.head();
  try {
    return call();
  } catch (error) {
    if (brain.head() !== before) letGo(brain);
    throw error;
  }
}

async function reachOnce() {
  const state = await linkState();
  if (!state.phone) return { paired: false };

  const brain = await wake();
  const mine = JSON.parse(linkPublic(state.secret)).public;
  const phone = state.phone;
  const device = deviceWord(phone.kind);
  let mineAfter = phone.mineAfter ?? 0;
  let theirsAfter = phone.theirsAfter ?? 0;
  let say = phone.say ?? null;
  let reachedAt = phone.reachedAt ?? null;
  let sent = 0;
  let took = 0;
  // True from the moment the core merged a page until every op of it is on
  // disk. A failure inside that leaves the brain holding ops the disk does not.
  let writing = false;

  /**
   * Writes these fields into the phone as it is stored now, keeping its
   * address, name and anything else. Answers false, and writes nothing, when
   * the phone was forgotten, paired again, or another paired while this reach
   * ran.
   */
  const keep = async (fields) =>
    Boolean(
      await changeLink((now) =>
        stillPaired(now, phone) ? { ...now, phone: { ...now.phone, ...fields } } : null
      )
    );
  const gone = async () => {
    const now = (await linkState()).phone;
    return {
      paired: false,
      reached: false,
      why:
        now?.public === phone.public
          ? `This ${device} was paired again while this try ran, so the try stopped.`
          : `This ${device} is not paired any more.`,
      sent,
      took,
    };
  };

  try {
    for (let round = 0; round < 25; round++) {
      // A brain let go may hold ops the disk does not, and a call carries
      // them to the phone: asked before every call, not only the first.
      alive(brain);
      // The sealing nonce is fresh every call, from this browser's CSPRNG, and
      // comes back as the ticket's `call`: the phone's answer opens only with
      // it, so an answer recorded on the network and replayed opens nowhere.
      const call = JSON.parse(
        brain.linkCall(state.secret, phone.public, randomHex(24), mineAfter, theirsAfter, PAGE)
      );
      const body = await toPhone(phone, "exchange", call.body, mine);

      // Forgotten or paired again while the phone was answering: what it
      // sent is not taken. Nothing is lost by it, because no cursor moves.
      if (!stillPaired(await linkState(), phone)) return gone();

      const answer = JSON.parse(
        changing(brain, () =>
          brain.linkTake(state.secret, phone.public, JSON.stringify(call.ticket), body)
        )
      );

      // Persisted before the cursor moves. An op merged and not written is one
      // this browser forgets on the next cold start and never asks for again.
      // A write that fails lets the brain go (`keepOps`).
      writing = true;
      await keepOps(brain, answer.taken);
      writing = false;
      // An older phone took none of what this call carried (`held: "mine"`),
      // and the cursor stayed where it was, so nothing was sent in any sense
      // a reader means.
      if (answer.held !== "mine") sent += call.sending;
      took += answer.taken.length;

      mineAfter = answer.mine_after;
      theirsAfter = answer.theirs_after;
      reachedAt = Date.now();
      say = answer.say || null;
      // Let go meanwhile by another write that failed: the call may have
      // carried an op the disk does not hold, and a cursor past it would skip
      // whatever the next brain records at its place. A write still running -
      // a save made just before this call, whose write had not finished when
      // the phone answered - is waited for first, since it can still fail.
      await writesSettled();
      alive(brain);
      const kept = await keep({ mineAfter, theirsAfter, reachedAt, why: null, answered: false, say });
      if (!kept) return gone();
      if (!answer.more) break;
    }
  } catch (error) {
    // **A page merged and not all written.** The brain in memory held ops the
    // disk does not, and the next exchange would have found them already
    // there, taken nothing, and moved the cursor past them - gone on the next
    // cold start. `keepOps` let the brain go, so the next wake replays the
    // disk, and the cursors, which did not move, ask for the rest again.
    const message = String(error?.message ?? error);
    // The phone was reached and answered, or never called; either way it was
    // this browser that could not go on, and telling the reader to open the
    // app would be wrong.
    const why =
      error instanceof BrainLost
        ? `This browser stopped this try, because a save just before it failed. ` +
          `It tries again next time.`
        : writing
          ? `this browser could not save what the ${device} sent, and asks ` +
            `for it again next time (${message})`
          : message;
    const answered = writing || error instanceof BrainLost || reachedButRefused(error);
    if (!(await keep({ why, answered }))) return gone();
    return { paired: true, reached: false, answered, why, sent, took, say };
  }

  // A reminder set on the phone arrives here as an op with no alarm attached,
  // and the badge counts what is waiting. Both are rebuilt from the log.
  if (took > 0) {
    await armReminders(brain);
    await badge();
  }
  return { paired: true, reached: true, sent, took, at: reachedAt, say };
}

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

  /**
   * Today's landscape (ADR-0094): what the core composes from the log, in the
   * light of the reader's own clock - the offset only, never their place.
   */
  async scene() {
    const brain = await wake();
    return JSON.parse(brain.scene(Date.now(), -new Date().getTimezoneOffset()));
  },

  async mapNodes() {
    const brain = await wake();
    return JSON.parse(brain.mapNodes(Date.now()));
  },

  /**
   * The reader's sky: **every concept on the paths they follow** (ADR-0058).
   *
   * `mapNodes` answers only what has been touched - deliberately, the core says
   * the untouched remainder is the caller's to draw - so a sky drawn from it
   * alone was three dots in an empty box for a reader's whole first week. The
   * roadmap already holds every concept in scope with its temperature; merged
   * with the touched nodes (which carry recall), it is the phone's sky: lit
   * where the reader has been, a ring everywhere else.
   */
  async sky() {
    const brain = await wake();
    const now = Date.now();
    const touched = JSON.parse(brain.mapNodes(now));
    const road = JSON.parse(brain.roadmap(now));
    const held = new Set(touched.map((node) => node.id));
    const steps = [...(road.slipping ?? []), ...(road.ready ?? []), ...(road.blocked ?? [])];
    // With no path chosen the roadmap has no scope, and the census counts the
    // whole syllabus instead - so the sky draws what the census counts, not
    // one star in a void beside a ruler of forty-nine ticks.
    const scope = steps.length > 0
      ? steps.map((step) => ({ id: step.concept, state: step.state }))
      : Object.keys(JSON.parse(brain.titles())).map((id) => ({ id, state: "unlit" }));
    const rest = scope
      .filter((node) => !held.has(node.id))
      .map((node) => ({ ...node, recall: node.state === "unlit" ? 0 : 1 }));
    return [...touched, ...rest];
  },

  /** What every concept is called, by the core's lexicon (ADR-0026). */
  async titles() {
    const brain = await wake();
    return JSON.parse(brain.titles());
  },

  /**
   * Why the repeatedly-failed cards are failing - the diagnosis the phone has
   * led Today with since ADR-0038, and the popup had no way to ask for.
   */
  async diagnose() {
    const brain = await wake();
    return JSON.parse(brain.diagnose(Date.now()));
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
   * What is waiting on the reader today: fading, asked for, due, left a while.
   *
   * The same list the phone shows, because it is the same core asked about the
   * same ops - nothing here was sent from the phone but ops (ADR-0068).
   */
  async toDo() {
    const brain = await wake();
    return waitingOnYou(brain, Date.now());
  },

  /**
   * The rest of today, as the core plans it (ADR-0103). The same plan the
   * phone draws, because it is the same core asked about the same ops - with
   * no nights and no screen time, which a browser does not have and never
   * reads: `"[]"` and `-1` are "none", not "zero".
   */
  async day() {
    const brain = await wake();
    return JSON.parse(brain.day(Date.now(), localOffset(), "[]", -1));
  },

  /**
   * Leaves one row for today, on this device.
   *
   * Not an op. Tomorrow and Done are decisions about a capture and are written
   * down; waving something away this afternoon is not, and a log that recorded
   * it would stop being worth reading.
   */
  async notToday({ key }) {
    const today = new Date().toDateString();
    const aside = await setAside(today);
    aside.add(String(key));
    await setMeta("notToday", { day: today, keys: [...aside] });
    return { ok: true };
  },

  /**
   * Marks a task done (ADR-0103). An op, unlike "not today": done is a fact
   * about the task, and the phone has to hear it.
   */
  async taskDone({ task, done = true }) {
    const brain = await wake();
    const now = Date.now();
    await record(brain, taskDoneOp(id("op", now), now, String(task), Boolean(done)));
    return { ok: true, task };
  },

  /**
   * Ask to be brought back to something at a given time.
   *
   * `atMs` is a wall-clock instant the caller computed. The core holds no clock
   * (I-4), so "this evening" is a question only a surface can answer - and the
   * surface is the only thing that knows the reader's timezone.
   *
   * One per capture: setting it again moves it, and the op log's order settles
   * which one is current with nothing to reconcile. ADR-0066.
   */
  async setReminder({ capture, atMs }) {
    const brain = await wake();
    const now = Date.now();

    await record(brain, reminderSetOp(id("op", now), now, capture, atMs));
    await chrome.alarms.create(alarmFor(capture), { when: atMs });

    return { ok: true, capture, at: atMs };
  },

  /**
   * Stop asking about something.
   *
   * A later fact rather than an erasure - the log never forgets that it was
   * once wanted. The alarm goes too, because an alarm is not a record.
   */
  async clearReminder({ capture }) {
    const brain = await wake();
    const now = Date.now();

    await record(brain, reminderClearedOp(id("op", now), now, capture));
    await chrome.alarms.clear(alarmFor(capture));

    return { ok: true, capture };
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
    // Each with its name beside it: the popup said "GMAT" where the phone says
    // "GMAT Focus", because it had only the id to go on.
    return JSON.parse(brain.exams()).map((exam) => ({ ...exam, name: examNames[exam.id] ?? exam.id }));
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
    // Built by the core, like every other op. This was the one the worker wrote
    // by hand, and a misspelt state would have been a silent no-op forever.
    await record(brain, captureTriagedOp(id("op", now), now, capture, state));
    await badge();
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
    // **`reviewOps`, never the bare `cardReviewedOp`.** A syllabus question is
    // not in the reader's log until they first answer it, and every projection
    // drops a review of a card it has never heard of. Until 23 Sep 2026 this
    // wrote the bare review, so every curated card graded here vanished: the
    // ladder advanced, because it counts the op, while no star lit and nothing
    // was scheduled - the trap `brain.dart` documents for the phone. The core
    // decides whether the card needs creating first, and answers one op or
    // two, in the order they must be recorded (`brain_wire::review_ops`).
    const pending = JSON.parse(brain.reviewOps(id("op", now), now, card, grade, tookMs));
    for (const op of pending) await record(brain, JSON.stringify(op));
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

  /**
   * The whole disclosure policy, and where the reader stands on it.
   *
   * **A system that decides what you can see owes you the list** (ADR-0071).
   * The phone has shown this since it was rebuilt; the browser never has, so
   * a reader who installed only the extension - which is most of them, because
   * it is the easiest half to install - had no way to see what was being held
   * back and no way to say they wanted it now.
   *
   * Nothing on the ladder gates anything. It decides only what to *volunteer*.
   */
  async ladder() {
    const brain = await wake();
    return JSON.parse(brain.ladder(Date.now()));
  },

  /**
   * Turns on every feature that has not arrived yet, in one batch.
   *
   * The switch that discharges the obligation above: progressive disclosure
   * without a way out is indistinguishable from a product that is simply
   * missing features.
   *
   * One op per feature rather than one op meaning "all", deliberately. The log
   * is append-only and forever, and a reader who does this on day one and then
   * asks in a year why the map was already there deserves to find the row that
   * says they turned it on themselves.
   */
  async enableEverything() {
    const brain = await wake();
    const now = Date.now();
    const rungs = JSON.parse(brain.ladder(now));

    let turned = 0;
    for (const rung of rungs) {
      if (rung.enabled || rung.handled) continue;
      await record(brain, featureEnabledOp(id("op", now + turned), now, rung.feature));
      turned++;
    }
    return { ok: true, turned };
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

  /** Where the reader drifts and when to say so (ADR-0099). */
  async drifting() {
    const brain = await wake();
    return JSON.parse(brain.drifting());
  },

  /**
   * Records the reader's answer about drifting: the places they typed, the
   * wait, or withdrawing. The core normalises the places and refuses a setting
   * nobody could have chosen; the alarm follows the answer, and withdrawing
   * forgets the sitting at once.
   */
  async setDrifting({ granted, places, minutes }) {
    const brain = await wake();
    const now = Date.now();
    await record(
      brain,
      driftingAllowedOp(id("op", now), now, Boolean(granted), JSON.stringify(places ?? []), minutes | 0),
    );
    if (!granted) await setMeta("drift", null);
    await armDrift(brain);
    return JSON.parse(brain.drifting());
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
    const outcome = JSON.parse(changing(brain, () => brain.import(text)));

    await keepOps(brain, outcome.ops);
    await badge();

    return {
      added: outcome.added,
      alreadyHad: outcome.already_had,
      fromSchema: outcome.from_schema,
      exportedAt: outcome.exported_at,
    };
  },

  /**
   * The phone this browser is paired with, if any. Never the key itself.
   *
   * `say` is the core's sentence about an update one side is waiting on,
   * from the last exchange; `why` is why the last try failed. Both are null
   * when there is nothing to say.
   */
  async phone() {
    const state = await linkState();
    const phone = state.phone;
    return {
      paired: Boolean(phone),
      name: phone?.name ?? null,
      // Paired before v2 told the browser what it was talking to: it was a
      // phone, because a phone was the only thing that listened.
      kind: phone ? (phone.kind ?? "phone") : null,
      host: phone?.host ?? null,
      port: phone?.port ?? null,
      reachedAt: phone?.reachedAt ?? null,
      why: phone?.why ?? null,
      // Whether the phone answered that last try and said no, rather than not
      // answering at all - which is the ordinary case of a phone not open.
      answered: Boolean(phone?.why && phone?.answered),
      say: phone?.say ?? null,
      pending: Boolean(state.pending),
    };
  },

  /**
   * Starts pairing with the phone at a typed code (ADR-0069).
   *
   * Answers with six digits to compare. **Nothing is pinned here**: the phone
   * is a stranger until the reader says the two screens match, which is what
   * `confirmPhone` records.
   */
  async pairPhone({ code }) {
    const brain = await wake();
    const state = await linkState();

    const where = JSON.parse(linkFind(code));
    const mine = JSON.parse(linkPublic(state.secret)).public;
    const myNonce = randomHex(32);

    // Both sides say what they are since v2: the phone keeps this browser in
    // its list of devices as a browser, by this name, and the browser shows
    // the phone's own name rather than a fixed one.
    const hello = JSON.parse(
      await toPhone(
        where,
        "hello",
        JSON.stringify({ public: mine, name: browserName(), kind: "browser" }),
        mine
      )
    );
    const revealed = JSON.parse(
      await toPhone(where, "reveal", JSON.stringify({ public: mine, nonce: myNonce }), mine)
    );

    // Refuses outright when the phone revealed a nonce other than the one it
    // committed to. That is not a typo; it is somebody in the middle.
    const digits = JSON.parse(
      linkCheckedDigits(hello.commit, mine, hello.public, myNonce, revealed.nonce)
    ).digits;

    // The listener sends its kind word as its name ("Phone"); the popup words
    // the device from the kind and uses a name only when it says more.
    const name = hello.name || "Your phone";
    const kind = hello.kind || "phone";
    await changeLink((now) => ({
      ...now,
      pending: { host: where.host, port: where.port, public: hello.public, name, kind },
    }));
    return { digits, name, kind };
  },

  /** The reader says the digits match. Only now is the phone's key pinned. */
  async confirmPhone() {
    const kept = await changeLink((now) =>
      now.pending
        ? {
            secret: now.secret,
            phone: {
              ...now.pending,
              // Which pairing this is: fresh at every They match, so a reach
              // still running for an earlier pairing of the same key is told
              // apart from this one (`stillPaired`).
              pairing: randomHex(8),
              mineAfter: 0,
              theirsAfter: 0,
              reachedAt: null,
              why: null,
              say: null,
            },
          }
        : null
    );
    if (!kept) return { error: "there is nothing waiting to be paired" };
    await armTheReach();
    return { ok: true, name: kept.phone.name };
  },

  /**
   * Forgets the phone. Its ops stay; only the key and the address go. A reach
   * still running finds it gone and writes nothing back (`reachOnce`), and so
   * does one still running when the same phone is paired again.
   */
  async forgetPhone() {
    await changeLink((now) => ({ secret: now.secret, phone: null }));
    await chrome.alarms.clear(REACH_ALARM);
    return { ok: true };
  },

  /** Calls the phone now, because the reader asked. */
  async reachPhone() {
    return reachPhone();
  },

  // ---- marking a passage (ADR-0007) ----

  /**
   * Whether this url is already saved, and under which capture.
   *
   * Answered from the library the worker already holds, so a page the reader
   * is merely *looking* at is never read, hashed or extracted to find out. The
   * content script asks this on load; a `null` means it does nothing at all.
   */
  async savedHere({ url }) {
    // **Both answers in one round trip**, deliberately. This runs on every page
    // the reader opens, and the content script needs two things from it: has
    // this page been kept, and may the pill be drawn here. Two messages would
    // be two wake-ups of a worker that is dead most of the time.
    const pill = await pillState(url);
    if (!url) return { capture: null, pill };

    const brain = await wake();
    const library = JSON.parse(brain.library());
    const all = [
      ...(library.inbox ?? []),
      ...(library.later ?? []),
      ...(library.archived ?? []),
    ];
    const found = all.find((item) => item.url === url);
    return { capture: found?.id ?? null, pill };
  },

  /**
   * Turns the page button off, here or everywhere.
   *
   * **Not an op, and this is the line rather than an oversight.** Where a
   * button sits is a fact about one browser on one machine, not about the
   * reader: the phone has no page to put it on, and a log that filled with
   * window furniture would stop being a log anybody reads. The same argument
   * `notToday` makes about waving a row away for an afternoon.
   *
   * So it lives in this worker's own storage, beside the phone's key and the
   * companion's "already spoke today" flag, and it does not cross to the
   * phone - which is correct, because there is nothing there for it to mean.
   */
  async pillSet({ on, hideHost, showHost }) {
    const held = (await getMeta("pill")) ?? {};
    const hidden = new Set(held.hidden ?? []);

    if (hideHost) hidden.add(hideHost);
    if (showHost) hidden.delete(showHost);

    const next = {
      on: typeof on === "boolean" ? on : held.on !== false,
      hidden: [...hidden].sort(),
    };
    await setMeta("pill", next);
    return next;
  },

  /** What the page button is set to, for the screen that draws the switch. */
  async pill() {
    return pillState(null);
  },

  /** Every passage marked in one saved thing, oldest first. */
  async highlights({ capture }) {
    if (!capture) return [];
    const brain = await wake();
    return JSON.parse(brain.highlights(capture));
  },

  /**
   * Marks a passage, saving the page first if it was never saved.
   *
   * **The save is free when it has already happened**: the library matches on
   * content hash, so a second save of the same page returns the capture that
   * exists rather than writing another one. That is what lets marking a
   * sentence be one press whether or not the reader saved the page first.
   */
  async mark({ extracted, exact, prefix, suffix, startHint, means, note }) {
    const saved = await save(extracted);
    const capture = saved?.capture;
    if (!capture) return { error: "that page could not be saved" };

    const brain = await wake();
    const now = Date.now();
    await record(
      brain,
      highlightAddedOp(
        id("op", now),
        now,
        id("hl", now),
        capture,
        exact,
        prefix ?? "",
        suffix ?? "",
        startHint ?? 0,
        means,
        note ?? undefined
      )
    );

    // The same courtesy a save gets: hand it to the phone if one is paired,
    // and never let a sleeping phone slow down the press that marked it.
    reachPhone().catch((error) => console.error("[constellation] phone", error));
    return { ok: true, capture };
  },

  // ---- the reader's own AI (ADR-0070) ----
  //
  // Five handlers and one rule: **the key never leaves this worker.** The popup
  // asks for an answer and is given words; it is never given the key, never
  // sees the request, and never opens a socket. That is the same boundary the
  // phone keeps, for the same reason — one place a secret can leak from is a
  // place you can actually guard.

  /** Everyone the core offers, in its order. */
  async aiProviders() {
    // A free function, not a method: it reads no log and needs no session.
    return JSON.parse(aiProviders());
  },

  /**
   * What is set up, and where the key sits.
   *
   * `safely` is always false and says so: a browser extension has no keystore,
   * and implying otherwise would be a lie about somebody's secret. The screen
   * that takes the key prints this.
   */
  async aiSetup() {
    return { setup: await ai.setup(), ready: await ai.ready(), safely: false };
  },

  /**
   * Keeps a provider and a key, **after the core has checked the address**.
   *
   * Checked here rather than at the first question, so "that address would send
   * your key over the open internet" is said while the reader is still looking
   * at the field they typed it into (I-53).
   */
  async aiUse({ chosen, key }) {
    const endpoint = JSON.stringify({
      dialect: chosen?.dialect ?? "",
      base_url: chosen?.base_url ?? "",
      model: chosen?.model ?? "",
    });
    // Throws a sentence written for a person, which the dispatcher turns into
    // `{ error }` and the screen prints where it happened.
    const checked = JSON.parse(aiCheck(endpoint));
    await ai.use({ provider: chosen.provider, ...checked }, key);
    return { setup: await ai.setup(), ready: await ai.ready() };
  },

  async aiForget() {
    await ai.forget();
    return { setup: null, ready: false };
  },

  /**
   * One question, on the reader's own key, about a concept or a capture.
   *
   * Both go through here because the only difference is which call the core
   * builds — and the metering op, the cache and the socket are identical.
   * `AiCallMade` is written only when a provider actually answered.
   */
  async aiAsk({ about, subject, fresh }) {
    const brain = await wake();
    const now = Date.now();

    const build = (chosen) => {
      const endpoint = JSON.stringify({
        dialect: chosen.dialect,
        base_url: chosen.base_url,
        model: chosen.model,
      });
      return about === "concept"
        ? brain.aiExplain(subject, endpoint, now)
        : brain.aiCaptureNote(subject, endpoint, now);
    };

    const spent = async (purpose, tokensIn, tokensOut) => {
      await record(brain, aiCallMadeOp(id(), Date.now(), purpose, tokensIn, tokensOut));
    };

    return ai.askOnce(brain, { subject, build, spent, fresh: Boolean(fresh) });
  },

  /** An answer already paid for, drawn the moment a screen opens. */
  async aiRemembered({ about, subject }) {
    const chosen = await ai.setup();
    if (!chosen) return { said: null };
    const purpose = about === "concept" ? "explain_deeper" : "summarise";
    return { said: await ai.remembered(purpose, subject, chosen.model) };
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
    // The brain held what was just wiped, so it may write nothing more.
    if (awake) letGo(awake);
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

/** Both entry points want the same two things done. */
function armEverything() {
  armTheAlarm().catch((error) => console.error("[constellation] alarm", error));
  linkState()
    .then((state) => (state.phone ? armTheReach() : undefined))
    .catch((error) => console.error("[constellation] phone", error));
  wake()
    .then(async (brain) => {
      await armReminders(brain);
      await armDrift(brain);
    })
    .catch((error) => console.error("[constellation] reminders", error));
}

// Alarms survive a worker being killed and a browser restart, but not a
// reinstall - and a reminder set on another device arrives here by sync with no
// alarm attached to it. Rebuilding from the log covers both.
chrome.runtime.onStartup.addListener(armEverything);

chrome.runtime.onInstalled.addListener(() => {
  // Idempotent: `create` on an existing alarm replaces it, so a reinstall or an
  // update does not end up with two.
  armEverything();

  // **Five ways in, and each one is the shortest path from a different
  // thought.** They are not variations on Save: a selection is a passage, a
  // link is a thing you have not opened, a video is a thing you will not read,
  // and "later" is a decision about your own time. Collapsing them into one
  // item would mean the commonest of them - keeping a lecture you are not
  // going to watch now - required loading it first.
  for (const [id, title, contexts] of MENUS) {
    chrome.contextMenus.create({ id, title, contexts });
  }
});

/**
 * What each menu item and each shortcut asks the page to do.
 *
 * One table, read by the menu builder, the click handler and the keyboard
 * handler, so a new way in cannot arrive in one of the three and be missing
 * from the others - which is how `save-selection` came to have a menu item and
 * no shortcut.
 */
const MENUS = [
  ["save-page", "Save this page", ["page"]],
  ["save-selection", "Send selection to brain", ["selection"]],
  ["save-link", "Keep this link for later", ["link"]],
  ["watch-later", "Watch later", ["video"]],
  ["remind-me", "Remind me about this…", ["page", "selection"]],
];

chrome.contextMenus.onClicked.addListener(async (info, tab) => {
  if (!tab?.id) return;

  // A link is the one context that carries something the page cannot be asked
  // for afterwards: which of its hundred links was right-clicked.
  if (info.menuItemId === "save-link" && info.linkUrl) {
    await chrome.tabs.sendMessage(tab.id, {
      cmd: "captureLink",
      href: info.linkUrl,
      text: info.selectionText || info.linkText || "",
    });
    return;
  }

  // **A video's page, not its media file.** `info.srcUrl` on a right-clicked
  // player is the blob or the CDN address of the stream itself - a thing with
  // no title, no runtime, and no life once the session token expires. What a
  // person means by "watch later" is the page.
  const cmd = {
    "save-selection": "captureSelection",
    "remind-me": "remindHere",
  }[info.menuItemId] ?? "capturePage";

  await chrome.tabs.sendMessage(tab.id, { cmd });
});

/** Which page command each keyboard shortcut is. */
const KEYS = {
  "save-page": "capturePage",
  "save-selection": "captureSelection",
  "remind-me": "remindHere",
};

chrome.commands.onCommand.addListener(async (command) => {
  const cmd = KEYS[command];
  if (!cmd) return;
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (tab?.id) await chrome.tabs.sendMessage(tab.id, { cmd });
});
