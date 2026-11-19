#!/usr/bin/env node
// The release APK, built the one way that works (ADR-0147).
//
// A release build without `BRAIN_CONTENT_URL` makes no network requests and
// shows only the roadmap the app ships with: on 3 Nov 2026 the owner opened
// such an APK and asked where the other 82 had gone. This passes the
// addresses every time, refuses to build over a stale core, and says where
// the APK landed.
//
//   node tools/build-apk.cjs            # arm64, for phones
//   node tools/build-apk.cjs --emulator # x86_64, for the emulator
//   node tools/build-apk.cjs --bundle   # the .aab for Play, both ABIs
//
// Every build ends with tools/check-16kb.cjs: Play refuses an app whose
// native libraries are not 16 KB aligned, and the core is not the only one.
//
// Addresses, each overridable from the environment:
//   BRAIN_CONTENT_URL  the content host (default: the 11x Worker)
//   BRAIN_HORIZON_URL  Saekhi Horizon's relay (the saekhi-horizon Worker)
//   BRAIN_CONNECT_URL  the connector host (the 11x-connect Worker)
//   BRAIN_PARTY_URL    the party host (the 11x-party Worker)
//   BRAIN_MODEL_URL    where the phone's small model is fetched from
//                      (ADR-0180); empty until the owner hosts the file, and
//                      the model is then not offered at all
//   BRAIN_MODEL_SHA256 that file's hash, printed by tools/understood/convert.py;
//                      the phone deletes any download that does not match
//
// The last three are deployed by the "Deploy the servers" workflow
// (ADR-0148). Until one is, its feature says the server could not be reached
// and everything else works. An empty value leaves that feature out.

"use strict";

const { execFileSync, spawnSync } = require("node:child_process");
const path = require("node:path");

const root = path.resolve(__dirname, "..");
const app = path.join(root, "app");

const defines = {
  BRAIN_CONTENT_URL:
    process.env.BRAIN_CONTENT_URL ?? "https://11x.jhajhria2112.workers.dev/content",
  BRAIN_HORIZON_URL:
    process.env.BRAIN_HORIZON_URL ?? "https://saekhi-horizon.jhajhria2112.workers.dev",
  BRAIN_CONNECT_URL:
    process.env.BRAIN_CONNECT_URL ?? "https://11x-connect.jhajhria2112.workers.dev",
  BRAIN_PARTY_URL: process.env.BRAIN_PARTY_URL ?? "https://11x-party.jhajhria2112.workers.dev",
  BRAIN_MODEL_URL: process.env.BRAIN_MODEL_URL ?? "",
  BRAIN_MODEL_SHA256: process.env.BRAIN_MODEL_SHA256 ?? "",
};

for (const [name, value] of Object.entries(defines)) {
  if (value.endsWith("/")) {
    console.error(`${name} ends with a slash; every path the app builds starts with one.`);
    process.exit(1);
  }
}

// A stale core is the other way an APK looks fine and is not.
try {
  execFileSync("node", [path.join(root, "tools", "core-freshness.cjs")], { stdio: "inherit" });
} catch {
  console.error("\nThe compiled core is stale. Rebuild it first (docs/runbooks/build-for-mobile.md).");
  process.exit(1);
}

const emulator = process.argv.includes("--emulator");
const bundle = process.argv.includes("--bundle");

// Two things that would get the store build refused (plan M04). Play's AI
// content policy wants *Report this answer* wherever AI text is shown, and
// that button exists only when the build names Horizon's relay (ADR-0147).
// And no accessibility service may ship (ADR-0114; ADR-0109's power is not
// built, and this keeps it so).
if (bundle) {
  if (defines.BRAIN_HORIZON_URL.length === 0) {
    console.error("A store bundle needs BRAIN_HORIZON_URL: without it no AI answer can be reported.");
    process.exit(1);
  }
  const manifest = require("node:fs").readFileSync(
    path.join(app, "android/app/src/main/AndroidManifest.xml"),
    "utf8",
  );
  if (manifest.includes("BIND_ACCESSIBILITY_SERVICE")) {
    console.error("The manifest declares an accessibility service; the store build refuses it (ADR-0114).");
    process.exit(1);
  }
}
const args = [
  "build",
  bundle ? "appbundle" : "apk",
  "--release",
  "--target-platform",
  bundle ? "android-arm64,android-x64" : emulator ? "android-x64" : "android-arm64",
  // **One ABI per APK.** `--target-platform` filters only Flutter's own
  // libraries; the core and ML Kit's text reader carried their x86_64 copies
  // into the phone's APK - about 16 MB a phone never runs (12 Nov 2026).
  // A bundle carries both, and Play hands each phone only its own.
  ...(bundle ? [] : ["--split-per-abi"]),
  ...Object.entries(defines)
    .filter(([, value]) => value.length > 0)
    .map(([name, value]) => `--dart-define=${name}=${value}`),
];

console.log(`flutter ${args.join(" ")}`);
const built = spawnSync("flutter", args, { cwd: app, stdio: "inherit" });
if (built.status !== 0) process.exit(built.status ?? 1);
const abi = emulator ? "x86_64" : "arm64-v8a";
const out = bundle
  ? path.join(app, "build/app/outputs/bundle/release/app-release.aab")
  : path.join(app, `build/app/outputs/flutter-apk/app-${abi}-release.apk`);
const aligned = spawnSync("node", [path.join(root, "tools", "check-16kb.cjs"), out], {
  stdio: "inherit",
});
if (aligned.status !== 0) process.exit(aligned.status ?? 1);
console.log(`\n${bundle ? "Bundle" : "APK"}: ${out}`);
