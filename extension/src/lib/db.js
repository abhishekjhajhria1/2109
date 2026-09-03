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
        tx.onerror = () => reject(tx.error);
        tx.onabort = () => reject(tx.error);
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
 * Stores a committed op.
 *
 * Idempotent: `put` on the same seq overwrites with identical content, so a
 * retry after a crash mid-write cannot duplicate anything.
 */
export async function putOp(op) {
  return run(OPS, "readwrite", (store) => {
    store.put(op);
    return { value: op };
  });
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
