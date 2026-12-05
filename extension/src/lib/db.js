// The op log on disk.
//
// IndexedDB is a filing cabinet with no opinions: it stores ops in sequence
// order and hands them back. Every decision about what an op means belongs to
// the WASM core. If you find yourself querying by anything other than sequence
// here, that query belongs in a projection instead.
//
// chrome.storage.local would have been simpler, but it caps out around 10MB
// even with unlimitedStorage and has no range queries - and "give me everything
// after #412" is the one query this whole architecture is built around.

const DB_NAME = "constellation";
const DB_VERSION = 1;
const OPS = "ops";
const META = "meta";

let opening = null;

/** Opens the database, creating it on first run. Cached per worker lifetime. */
function open() {
  if (opening) return opening;

  opening = new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, DB_VERSION);

    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains(OPS)) {
        // Keyed by seq, so reads are a range scan rather than a filter.
        db.createObjectStore(OPS, { keyPath: "seq" });
      }
      if (!db.objectStoreNames.contains(META)) {
        db.createObjectStore(META);
      }
    };

    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
    // A blocked upgrade means another tab holds an older version open. Failing
    // loudly beats hanging forever with no explanation.
    request.onblocked = () =>
      reject(new Error("database upgrade blocked by another open tab"));
  });

  return opening;
}

function run(store, mode, work) {
  return open().then(
    (db) =>
      new Promise((resolve, reject) => {
        const tx = db.transaction(store, mode);
        const result = work(tx.objectStore(store));
        tx.oncomplete = () => resolve(result.value);
        // A request that fails reaches `onerror` before its transaction is
        // aborted, and `tx.error` is only set by the abort - so the request's
        // own error is the one that says what happened.
        tx.onerror = (event) =>
          reject(tx.error ?? event?.target?.error ?? new Error("the write failed"));
        tx.onabort = () => reject(tx.error ?? new Error("the write was abandoned"));
      })
  );
}

/** Every stored op, in sequence order. */
export async function allOps() {
  return run(OPS, "readonly", (store) => {
    const box = { value: [] };
    const request = store.getAll();
    request.onsuccess = () => {
      box.value = request.result;
    };
    return box;
  });
}

/**
 * Stores a committed op, at a position nothing on disk holds yet.
 *
 * **`add`, never `put`.** Every op written here was just committed by the core
 * at a fresh position - by `append`, by a merge from the phone, or by an
 * import, each of which numbers past the log's head - and nothing ever writes
 * an op again. So a position already taken means two brains gave out the same
 * one, and `put` would let the second op silently replace the first: the
 * overwrite that once ate this log's oldest op on every wake. `add` refuses it,
 * and the write fails out loud instead.
 */
export async function putOp(op) {
  try {
    return await run(OPS, "readwrite", (store) => {
      store.add(op);
      return { value: op };
    });
  } catch (error) {
    if (error?.name === "ConstraintError") {
      throw new Error(`another change already holds place ${op.seq} in this browser's log`);
    }
    throw error;
  }
}

/** How many ops are stored. */
export async function countOps() {
  return run(OPS, "readonly", (store) => {
    const box = { value: 0 };
    const request = store.count();
    request.onsuccess = () => {
      box.value = request.result;
    };
    return box;
  });
}

/** Reads a stored setting. */
export async function getMeta(key) {
  return run(META, "readonly", (store) => {
    const box = { value: undefined };
    const request = store.get(key);
    request.onsuccess = () => {
      box.value = request.result;
    };
    return box;
  });
}

/** Writes a setting. */
export async function setMeta(key, value) {
  return run(META, "readwrite", (store) => {
    store.put(value, key);
    return { value };
  });
}

/**
 * Deletes every op.
 *
 * Exposed deliberately, and only for the case where stored ops predate a schema
 * the current build can read. Nothing else should ever call this - the log is
 * the only thing in the system that cannot be rebuilt.
 */
export async function wipeOps() {
  return run(OPS, "readwrite", (store) => {
    store.clear();
    return { value: true };
  });
}
