// ULID generation.
//
// Ids are minted here, at the edge, and never inside the core - generating one
// needs randomness, and randomness inside a projection would break replay
// determinism (invariant I-4). See ADR-0005.
//
// ULIDs rather than UUIDv4 because they sort by creation time. That means the
// op log's natural key order matches its causal order, which makes reading a
// raw log by hand possible when something has gone wrong at 2am.

const ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"; // Crockford base32, no I/L/O/U
const TIME_LEN = 10;
const RANDOM_LEN = 16;

function encodeTime(now, length) {
  let out = "";
  for (let i = length - 1; i >= 0; i--) {
    const mod = now % 32;
    out = ALPHABET[mod] + out;
    now = (now - mod) / 32;
  }
  return out;
}

function encodeRandom(length) {
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  let out = "";
  for (let i = 0; i < length; i++) out += ALPHABET[bytes[i] % 32];
  return out;
}

/** A new ULID for the given instant (defaults to now). */
export function ulid(at = Date.now()) {
  return encodeTime(at, TIME_LEN) + encodeRandom(RANDOM_LEN);
}

/** A prefixed id, so a raw log is readable without cross-referencing. */
export function id(prefix, at = Date.now()) {
  return `${prefix}_${ulid(at)}`;
}
