// The bundle you are actually running, held to the core it was built from.
//
//   node extension/test/vendor.cjs
//
// `extension/vendor/brain/` is a build artefact - its own `.gitignore` is `*`,
// so it is never committed and a fresh clone has none. It is, however, the only
// core that runs when you load the folder unpacked, and **nothing rebuilds it
// when `crates/` changes.** So it drifts on the machine of whoever is working,
// silently, and the surface they are testing stops being the core they are
// editing.
//
// That is not hypothetical. On 15 Sep 2026 this bundle was two weeks and two
// schema versions behind the core, which is part of how a completely broken
// save path stayed invisible.
//
// # What this is for, and where
//
// A developer guard, not really a CI gate: in CI there is no vendor/ to check
// and this skips. Run it after touching `crates/` and before believing anything
// you see in Chrome.
//
// # Why the type definitions rather than the wasm
//
// The `.wasm` is not reproducible between machines - wasm-opt version, paths and
// codegen all move - so comparing bytes would fail on noise. The `.d.ts`
// describes the API rather than the transport, and catches the thing that
// actually breaks an extension: a method the JavaScript calls under a name the
// core does not export.

"use strict";

const fs = require("fs");
const path = require("path");

const root = path.resolve(__dirname, "..", "..");
const SHIPPED = path.join(root, "extension", "vendor", "brain", "brain.d.ts");
const FRESH = path.join(root, "target", "wasm-nodetest", "brain.d.ts");

// No vendor/ is the normal state of a fresh clone and of CI. Nothing has drifted
// because nothing has been built; that is not a failure.
if (!fs.existsSync(SHIPPED)) {
  console.log("SKIP  no bundle in extension/vendor/brain - nothing to compare.");
  console.log("      Build it before loading unpacked:");
  console.log("        cd crates/wasm && wasm-pack build --target web \\");
  console.log("          --out-dir ../../extension/vendor/brain --out-name brain --release");
  process.exit(0);
}

if (!fs.existsSync(FRESH)) {
  console.log("FAIL  no fresh build to compare against.");
  console.log("      cd crates/wasm && wasm-pack build --target nodejs \\");
  console.log("        --out-dir ../../target/wasm-nodetest --out-name brain --release");
  process.exit(1);
}

/**
 * The public API in a `.d.ts`, as a set of one-line declarations.
 *
 * Two things only: the members of `export class Brain`, and the top-level op
 * builders. Everything after them is transport - the `--target web` build
 * declares an `InitOutput` holding the raw wasm import table plus two init
 * functions, and the `nodejs` build declares none of it, because that half is
 * how the module loads rather than what it offers. Comparing it would report a
 * difference on every line, forever.
 *
 * Doc comments go too: rewording one is not a drift.
 */
function surface(file) {
  const out = new Set();
  let inBrain = false;

  for (const raw of fs.readFileSync(file, "utf8").split("\n")) {
    const line = raw.trim();
    if (!line) continue;
    if (line.startsWith("/*") || line.startsWith("*") || line.startsWith("//")) continue;

    if (line.startsWith("export class Brain")) {
      inBrain = true;
      out.add(line);
      continue;
    }
    if (inBrain) {
      if (line === "}") {
        inBrain = false;
        continue;
      }
      out.add(`Brain.${line}`);
      continue;
    }
    // `initSync` and `__wbg_init` are the web build's loader entry points and have
    // no nodejs counterpart. Transport again, not API.
    if (line.startsWith("export function ") && !/export function (initSync|__wbg_init)/.test(line)) {
      out.add(line);
    }
  }
  return out;
}

const shipped = surface(SHIPPED);
const fresh = surface(FRESH);

const missing = [...fresh].filter((d) => !shipped.has(d));
const extra = [...shipped].filter((d) => !fresh.has(d));

if (missing.length || extra.length) {
  for (const d of missing) console.log(`FAIL  vendor/ is missing:  ${d}`);
  for (const d of extra) console.log(`FAIL  vendor/ still has:   ${d}`);
  console.log(
    `\nThe two builds disagree in ${missing.length + extra.length} place(s).`,
  );
  // **Which one is stale is decided by the direction**, and naming the wrong
  // one costs a rebuild and then the identical failure again. `missing` means
  // the core grew something the shipped bundle has not got. `extra` alone means
  // the shipped bundle is the newer one, and the nodejs build these harnesses
  // compare against is what nobody rebuilt - which is what happened on
  // 20 Sep 2026, to somebody following this very message.
  if (missing.length) {
    console.log("The shipped bundle is behind. Rebuild it:");
    console.log("  cd crates/wasm && wasm-pack build --target web \\");
    console.log("    --out-dir ../../extension/vendor/brain --out-name brain --release");
  } else {
    console.log("vendor/ is the newer one; the reference build is behind:");
    console.log("  cd crates/wasm && wasm-pack build --target nodejs \\");
    console.log("    --out-dir ../../target/wasm-nodetest --out-name brain --release");
  }
  process.exit(1);
}

console.log(`${shipped.size} declarations agree between vendor/ and the core`);
console.log("\nALL PASS");
