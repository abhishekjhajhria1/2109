#!/usr/bin/env node
//
// Is the core each surface actually carries the core in `crates/`?
//
// Three surfaces consume one core (AGENTS.md rule 3) and **each carries its own
// compiled copy, built by hand at a different moment**:
//
//   app/android/app/src/main/jniLibs/*/libbrain.so   cargo, copied by hand
//   app/ios/rust/{sim,device}/libbrain.a             cargo, copied by hand
//   extension/vendor/brain/brain_bg.wasm             wasm-pack
//
// Nothing rebuilds any of them for you, and on 20 Sep 2026 that cost a week:
// `libbrain.so` was seven days behind `crates/`, missing twenty exports the
// Dart side looks up by name, so **the Android app could not start** - while
// `cargo test`, `cargo clippy`, `flutter analyze`, `flutter test` and every
// extension harness were green, because not one of them looks at a `.so`.
//
// The schema guard in `brain.dart` catches only the case where the schema
// number moved. A pure logic change - a different interval, a fixed lexicon, a
// new FFI export - moves nothing it can see, and the failure is then a wrong
// number on a screen or a missing-symbol crash on a tap.
//
// ## How it works
//
// A content fingerprint, not a timestamp. A fresh `git clone` gives every file
// the same mtime, so a date comparison is meaningless the moment CI runs it -
// and CI is exactly where this needs to bite, because the `.so` files are
// committed.
//
// Each artefact gets a `.built-from` file beside it holding the fingerprint of
// the core sources it was built from. `--record` writes one; the default mode
// recomputes and compares.
//
// An artefact that is not present at all is **not** a failure: the iOS archives
// and the wasm bundle are git-ignored and are absent on any machine that has
// not built them. What fails is an artefact that exists and disagrees.
//
// ## Usage
//
//   node tools/core-freshness.cjs                                  check every artefact present
//   node tools/core-freshness.cjs --record --profile mobile        stamp the phone libraries just built
//   node tools/core-freshness.cjs --record --profile release       stamp the wasm just built
//   node tools/core-freshness.cjs --record --profile mobile --all  stamp them anyway
//
// `--record` goes in the same breath as the copy - see
// docs/runbooks/build-for-mobile.md and run-on-ios.md.
//
// ## Why `--record` refuses some of what it is asked to stamp
//
// It used to stamp **everything present**, which made it possible to rebuild
// one artefact, run the documented `--record`, and have the other two certified
// as fresh without anybody touching them. That happened on 20 Sep 2026, to this
// tool, an hour after it was written to prevent exactly that: two `.so` files
// were rebuilt and the wasm bundle - untouched, a week old - was stamped in the
// same breath and went from STALE to current with no build behind it.
//
// So a stamp now needs the artefact to be **newer than every core source**.
// That is an mtime comparison, which is the thing the fingerprint exists to
// avoid - and it is the right test here for the opposite reason: the question
// is not "were these bytes built from these sources" (a clone cannot answer
// that with dates) but "did this file get written after the last source edit,
// on this machine, just now". A build writes the file; an untouched artefact
// keeps yesterday's date and is refused.
//
// `--all` is the escape hatch for the one honest case - an artefact copied in
// from elsewhere, or a clone where the dates mean nothing - and it says in the
// output that it was used.
//
// ## And which profile built it (ADR-0084)
//
// Fresh sources are not enough. The phone libraries must be built with
// `--profile mobile`, which unwinds, so a panic in the core is caught at the
// boundary instead of taking the app down. A `.so` built with plain `--release`
// is the same core and aborts on the first panic - and no test, no analyzer and
// no emulator run can tell the two apart. So a stamp now says which profile
// built it, `--record` must be told (`--profile mobile` or `--profile release`)
// and stamps only the artefacts that profile is for, and the check calls a
// phone library built any other way stale.
//
// A stamp written before this rule has no profile and reads as `release`,
// because that is what every artefact was built with until 23 Sep 2026.

const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

const ROOT = path.resolve(__dirname, "..");

/** Every surface's compiled copy of the core, and what to call it. */
const ARTEFACTS = [
  {
    what: "Android arm64",
    file: "app/android/app/src/main/jniLibs/arm64-v8a/libbrain.so",
    how: "docs/runbooks/build-for-mobile.md",
    profile: "mobile",
  },
  {
    what: "Android x86_64",
    file: "app/android/app/src/main/jniLibs/x86_64/libbrain.so",
    how: "docs/runbooks/build-for-mobile.md",
    profile: "mobile",
  },
  {
    what: "iOS simulator",
    file: "app/ios/rust/sim/libbrain.a",
    how: "docs/runbooks/run-on-ios.md",
    profile: "mobile",
  },
  {
    what: "iOS device",
    file: "app/ios/rust/device/libbrain.a",
    how: "docs/runbooks/run-on-ios.md",
    profile: "mobile",
  },
  {
    what: "Extension wasm",
    file: "extension/vendor/brain/brain_bg.wasm",
    how: "docs/runbooks/build-and-load-the-extension.md",
    // wasm-pack builds with `release`, which aborts: that is what keeps the
    // bundle small, and a panic there kills a service worker Chrome restarts.
    profile: "release",
  },
];

/**
 * Everything that changes what the core answers.
 *
 * The sources, every manifest, the lockfile and the toolchain pin. Not the
 * surfaces: a Dart or JavaScript change cannot make a compiled core stale.
 *
 * **And not `tests/` or `benches/` either.** Cargo compiles those into their
 * own binaries; not one byte of them reaches a `cdylib` or a `staticlib`, so a
 * test edit cannot change what a shipped core answers. Including them meant
 * that editing an integration test marked all three cores stale and demanded a
 * rebuild that would produce identical bytes — which is this tool crying wolf,
 * the failure its own header worries about, and the fastest way to teach
 * somebody to run `--record --all` without reading why.
 *
 * Found 21 Sep 2026, editing `crates/wire/tests/bundles.rs` for ADR-0082.
 *
 * `#[cfg(test)]` modules inside `src/` are still counted, because they share a
 * file with code that does ship and no file-level rule can separate them. That
 * is the conservative direction: it over-reports, never under-reports.
 */
function coreSources() {
  const found = [];

  const walk = (dir) => {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) {
        if (entry.name === "target" || entry.name === "node_modules") continue;
        if (entry.name === "tests" || entry.name === "benches") continue;
        walk(full);
      } else if (entry.name.endsWith(".rs") || entry.name === "Cargo.toml") {
        found.push(full);
      }
    }
  };
  walk(path.join(ROOT, "crates"));

  for (const extra of ["Cargo.lock", "Cargo.toml", "rust-toolchain.toml"]) {
    const full = path.join(ROOT, extra);
    if (fs.existsSync(full)) found.push(full);
  }

  // Sorted by repo-relative path with forward slashes, so Windows and Linux
  // agree - otherwise CI and a laptop compute two different fingerprints for
  // identical sources and the check cries wolf on every push.
  return found
    .map((f) => path.relative(ROOT, f).split(path.sep).join("/"))
    .sort();
}

function fingerprint() {
  const hash = crypto.createHash("sha256");
  for (const rel of coreSources()) {
    hash.update(rel);
    hash.update("\0");
    // Newlines normalised: a checkout with `core.autocrlf` on must not read as
    // a different core from one without it.
    const bytes = fs.readFileSync(path.join(ROOT, rel));
    hash.update(bytes.toString("utf8").replace(/\r\n/g, "\n"));
    hash.update("\0");
  }
  return hash.digest("hex").slice(0, 32);
}

const stampOf = (artefact) => path.join(ROOT, artefact.file + ".built-from");

/** A stamp is `<fingerprint> <profile>`; one written before profiles is `release`. */
function readStamp(artefact) {
  if (!fs.existsSync(stampOf(artefact))) return null;
  const [print, profile] = fs.readFileSync(stampOf(artefact), "utf8").trim().split(/\s+/);
  return { print, profile: profile ?? "release" };
}

/** The value after `--profile`, or null. */
function profileArgument() {
  const at = process.argv.indexOf("--profile");
  return at >= 0 ? process.argv[at + 1] ?? null : null;
}

/**
 * The moment the core last changed on this machine.
 *
 * Used **only** to decide whether a `--record` is stamping something somebody
 * actually built. Never used to decide whether an artefact is stale - that is
 * the fingerprint's job, and a clone's dates would answer it wrongly.
 */
function newestSourceTime() {
  let newest = 0;
  for (const rel of coreSources()) {
    const at = fs.statSync(path.join(ROOT, rel)).mtimeMs;
    if (at > newest) newest = at;
  }
  return newest;
}

function main() {
  const record = process.argv.includes("--record");
  const anyway = process.argv.includes("--all");
  const profile = profileArgument();

  if (record && profile !== "mobile" && profile !== "release") {
    console.log(
      "--record needs --profile mobile (the phone libraries) or --profile release\n" +
        "(the extension's wasm), naming the profile that built what you are\n" +
        "stamping. ADR-0084: a phone library built with --release aborts on a panic."
    );
    return 1;
  }

  const now = fingerprint();
  const sources = coreSources().length;

  console.log(`core fingerprint ${now}  (${sources} source files)\n`);

  let stale = 0;
  let present = 0;
  let stamped = 0;
  let refused = 0;
  const newestSource = record ? newestSourceTime() : 0;

  for (const artefact of ARTEFACTS) {
    const file = path.join(ROOT, artefact.file);
    const label = artefact.what.padEnd(16);

    if (!fs.existsSync(file)) {
      console.log(`  ${label} not built here`);
      continue;
    }
    present++;

    if (record && artefact.profile !== profile) {
      // Not this build's business. Stamping it would certify an artefact the
      // command that was just run did not produce.
      console.log(`  ${label} left alone   (built with --profile ${artefact.profile})`);
      continue;
    }

    if (record) {
      // **A stamp is a claim that somebody built this**, and the only evidence
      // available is that the file is newer than the sources. Without this,
      // rebuilding one artefact and running the documented `--record` silently
      // certifies the others - which is how this tool marked a week-old wasm
      // bundle current an hour after being written to prevent that.
      const built = fs.statSync(file).mtimeMs;
      const unbuilt = built < newestSource;

      if (unbuilt && !anyway) {
        refused++;
        console.log(`  ${label} NOT STAMPED  older than crates/`);
        console.log(`  ${" ".repeat(16)}            rebuild: ${artefact.how}`);
        console.log(
          `  ${" ".repeat(16)}            or --all if it was built elsewhere`
        );
        continue;
      }

      fs.writeFileSync(stampOf(artefact), `${now} ${profile}\n`);
      console.log(`  ${label} stamped${unbuilt ? "      (--all, unbuilt here)" : ""}`);
      stamped++;
      continue;
    }

    const stamp = readStamp(artefact);

    if (stamp && stamp.print === now && stamp.profile === artefact.profile) {
      console.log(`  ${label} current`);
    } else if (stamp && stamp.print === now) {
      stale++;
      console.log(
        `  ${label} STALE     built with --profile ${stamp.profile}, ` +
          `needs --profile ${artefact.profile} (ADR-0084)`
      );
      console.log(`  ${" ".repeat(16)}           rebuild: ${artefact.how}`);
    } else {
      stale++;
      console.log(
        `  ${label} STALE     built from ${stamp?.print ?? "an unrecorded core"}`
      );
      console.log(`  ${" ".repeat(16)}           rebuild: ${artefact.how}`);
    }
  }

  if (record) {
    console.log(`\nstamped ${stamped} artefact(s)`);
    if (refused > 0) {
      // Not a failure: stamping two of three after building two of three is the
      // ordinary case, and the next plain run calls the third stale anyway. It
      // is said out loud because the whole failure this tool exists for is
      // somebody believing a core is fresh when nobody built it.
      console.log(
        `${refused} refused - nothing built them, so nothing certifies them.`
      );
    }
    return 0;
  }

  if (stale > 0) {
    console.log(
      `\n${stale} of ${present} compiled cores do not match crates/.\n` +
        "A surface carrying one of these answers last week's questions, and\n" +
        "every other check in this repo will stay green while it does."
    );
    return 1;
  }

  console.log(
    present === 0
      ? "\nNothing compiled on this machine, so nothing can be stale."
      : `\n${present} compiled core(s), all built from these sources.`
  );
  return 0;
}

process.exit(main());
