// ULID generation.
//
// Ids are minted here, at the edge, and never inside the core - generating one
// needs randomness, and randomness inside a projection would break replay
// determinism (invariant I-4). See ADR-0005.
//
// ULIDs rather than UUIDv4 because they sort by creation time. That means the
// op log's natural key order matches its causal order, which makes reading a
// raw log by hand possible when something has gone wrong at 2am.
//
// **Monotonic within a millisecond**, as the ULID spec's monotonic mode
// describes. Ops that share a millisecond fold by id (ADR-0067), so sixteen
// fresh random characters per id let a reminder set and then cleared in one
// millisecond fold as cleared-then-set. Within a millisecond the next id is the
// previous one's random part plus one, and one worker's ids keep the order they
// were minted in. See `test/ulid.cjs`.

const ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"; // Crockford base32, no I/L/O/U
const TIME_LEN = 10;
const RANDOM_LEN = 16;

/** The millisecond the last id was minted for, and its random part as digits. */
let lastAt = -1;
const lastRandom = new Uint8Array(RANDOM_LEN);

function encodeTime(now, length) {
  let out = "";
  for (let i = length - 1; i >= 0; i--) {
    const mod = now % 32;
    out = ALPHABET[mod] + out;
    now = (now - mod) / 32;
  }
  return out;
}

/** Sixteen fresh digits. 256 is a multiple of 32, so `% 32` is unbiased. */
function freshRandom() {
  const bytes = new Uint8Array(RANDOM_LEN);
  crypto.getRandomValues(bytes);
  for (let i = 0; i < RANDOM_LEN; i++) lastRandom[i] = bytes[i] % 32;
}

/**
 * Adds one to the random part, carrying. False only when all eighty bits were
 * already at their maximum - which is a fresh random part's problem, not ours.
 */
function increment() {
  for (let i = RANDOM_LEN - 1; i >= 0; i--) {
    if (lastRandom[i] < 31) {
      lastRandom[i]++;
      return true;
    }
    lastRandom[i] = 0;
  }
  return false;
}

/** A new ULID for the given instant (defaults to now). */
export function ulid(at = Date.now()) {
  if (at !== lastAt || !increment()) {
    lastAt = at;
    freshRandom();
  }
  let random = "";
  for (const digit of lastRandom) random += ALPHABET[digit];
  return encodeTime(at, TIME_LEN) + random;
}

/** A prefixed id, so a raw log is readable without cross-referencing. */
export function id(prefix, at = Date.now()) {
  return `${prefix}_${ulid(at)}`;
}
