// The sitting clock for noticing a drift (ADR-0099).
//
// Pure, and `now` is an argument, so the awkward cases - a laptop asleep for
// an hour, a two-minute detour, a tab switched a hundred times - are testable
// without a browser (`test/drift.cjs`).
//
// **What goes in is already allowed.** The worker asks the core
// (`brain.mayNoticeDrift`) before it calls `observe` with a host; a host the
// core said no to arrives here as `null` and is never stored, compared or
// counted. That is rule 4 of AGENTS.md and I-75, and it is why this file has no
// list of places of its own.
//
// What this keeps is one sitting and nothing more: how long, which of the
// reader's places was last in front, and whether this sitting has been spoken
// to. It is not a history. When a sitting ends it is gone.

/** A break this long, away from every one of the reader's places, ends a sitting. */
export const AWAY_MS = 3 * 60_000;

/**
 * The most one observation can add. The worker looks every minute while a
 * sitting runs, so a longer gap means the machine slept or the worker was
 * stopped - time nobody spent on a feed, and never counted as if they had.
 */
export const LONGEST_STEP_MS = 90_000;

/** At most this many notices a day, whatever the sittings. */
export const MOST_A_DAY = 3;

/** No sitting. */
export function empty() {
  return { spent: 0, lastOn: null, awaySince: null, place: null, spoke: false };
}

/**
 * One look at what is in front: `place` is a host the core allowed, or null
 * when the front tab is anywhere else, the browser is not in front, or the
 * machine is idle or locked. Returns the next state; never mutates.
 */
export function observe(state, place, now) {
  const s = { ...empty(), ...(state ?? {}) };
  if (place) {
    // Back from a real break: a new sitting.
    if (s.awaySince !== null && now - s.awaySince >= AWAY_MS) {
      return { spent: 0, lastOn: now, awaySince: null, place, spoke: false };
    }
    let spent = s.spent;
    if (s.lastOn !== null && s.awaySince === null) {
      spent += Math.max(0, Math.min(now - s.lastOn, LONGEST_STEP_MS));
    }
    return { spent, lastOn: now, awaySince: null, place, spoke: s.spoke };
  }
  // Somewhere else. The time up to now still counts, then the break starts.
  if (s.lastOn !== null && s.awaySince === null) {
    const spent = s.spent + Math.max(0, Math.min(now - s.lastOn, LONGEST_STEP_MS));
    return { ...s, spent, lastOn: null, awaySince: now };
  }
  if (s.awaySince !== null && now - s.awaySince >= AWAY_MS) return empty();
  return s;
}

/** Whole minutes of this sitting, as the core is asked about them. */
export function minutes(state) {
  return Math.floor((state?.spent ?? 0) / 60_000);
}

/** Whether a sitting is running, so the worker knows to keep looking. */
export function running(state) {
  return Boolean(state && (state.lastOn !== null || state.awaySince !== null));
}

/**
 * Whether today still has room for a notice. `day` is the reader's local date
 * as a string; `said` is `{ day, count }` from storage.
 */
export function roomToday(said, day) {
  return !said || said.day !== day || said.count < MOST_A_DAY;
}

/** The count after one more notice today. */
export function spent(said, day) {
  return { day, count: said && said.day === day ? said.count + 1 : 1 };
}

/**
 * The host of a tab's address, or null for anything that is not a web page
 * (`chrome://`, a PDF from disk, the new-tab page). Nothing else of the
 * address is read.
 */
export function hostOf(url) {
  if (typeof url !== "string") return null;
  try {
    const parsed = new URL(url);
    return parsed.protocol === "https:" || parsed.protocol === "http:" ? parsed.hostname : null;
  } catch {
    return null;
  }
}
