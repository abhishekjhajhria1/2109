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
//
// Addresses, each overridable from the environment:
//   BRAIN_CONTENT_URL  the content host (default: the 11x Worker)
//   BRAIN_HORIZON_URL  Saekhi Horizon's relay (the saekhi-horizon Worker)
//   BRAIN_CONNECT_URL  the connector host (the 11x-connect Worker)
//   BRAIN_PARTY_URL    the party host (the 11x-party Worker)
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
const args = [
  "build",
  "apk",
  "--release",
  "--target-platform",
  emulator ? "android-x64" : "android-arm64",
  // **One ABI per APK.** `--target-platform` filters only Flutter's own
  // libraries; the core and ML Kit's text reader carried their x86_64 copies
  // into the phone's APK - about 16 MB a phone never runs (12 Nov 2026).
  "--split-per-abi",
  ...Object.entries(defines)
    .filter(([, value]) => value.length > 0)
    .map(([name, value]) => `--dart-define=${name}=${value}`),
];

console.log(`flutter ${args.join(" ")}`);
const built = spawnSync("flutter", args, { cwd: app, stdio: "inherit" });
if (built.status !== 0) process.exit(built.status ?? 1);
const abi = emulator ? "x86_64" : "arm64-v8a";
console.log(`\nAPK: ${path.join(app, `build/app/outputs/flutter-apk/app-${abi}-release.apk`)}`);
