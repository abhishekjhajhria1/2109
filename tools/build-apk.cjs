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
//   node tools/build-apk.cjs --no-message-watch
//                                       # the test APK handed over by hand,
//                                       # without the notification listener
//                                       # or SEND_SMS
//   node tools/build-apk.cjs --no-assistant
//                                       # the same, and without Saekhi as the
//                                       # phone's assistant: the next suspect
//                                       # if the first is still refused
//
// **Why a test APK leaves the listener out** (7 Dec 2026): Play Protect in
// India refuses an app installed from a browser, a chat app or a file
// manager when its manifest declares notification access, and offers no
// way to install anyway. It reads the manifest at install, so no prompt the
// app shows can get round it; the Play Store is not refused. The test APK
// is the whole app but busy replies and texts Saekhi sends itself
// (ADR-0182), and lands beside the full one as
// app-arm64-v8a-release-sideload.apk. See docs/known-traps.md.
//
// **And SEND_SMS** (8 Dec 2026): the 7 Dec test APK, listener gone, was
// still refused on the owner's phone, and SEND_SMS was its one SMS
// permission. Google's page does not name it; it is the likeliest cause.
//
// **And the assistant, if that is not enough** (8 Dec 2026): a test APK
// still refused with neither has one thing left that a scanner might read
// as reaching into other apps - the voice interaction service behind a long
// press of the power button, and its recognizer (ADR-0114). Google does not
// name it either; this leaves it out alone, so the refusal that goes away
// says which it was. See app/android/app/src/sideload-no-assistant.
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
const quiet = process.argv.includes("--no-assistant");
const sideload = quiet || process.argv.includes("--no-message-watch");
if (sideload && bundle) {
  console.error("The Play bundle is the whole app; a test APK is for handing over by hand.");
  process.exit(1);
}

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
const env = { ...process.env };
if (sideload) env.SAEKHI_NO_MESSAGE_WATCH = "1";
else delete env.SAEKHI_NO_MESSAGE_WATCH;
if (quiet) env.SAEKHI_NO_ASSISTANT = "1";
else delete env.SAEKHI_NO_ASSISTANT;
// **A build that never started leaves the last APK in place** (9 Dec 2026):
// with `flutter` missing from PATH, spawnSync failed at once, the exit code
// was lost in a `| tail`, and an APK from before the change was sent as the
// new one. Say why it did not start, and refuse an output older than now.
const started = Date.now();
const built = spawnSync("flutter", args, { cwd: app, stdio: "inherit", env });
if (built.error) {
  console.error(`flutter did not start: ${built.error.message}. Is it on PATH?`);
  process.exit(1);
}
if (built.status !== 0) process.exit(built.status ?? 1);
const abi = emulator ? "x86_64" : "arm64-v8a";
const out = bundle
  ? path.join(app, "build/app/outputs/bundle/release/app-release.aab")
  : path.join(app, `build/app/outputs/flutter-apk/app-${abi}-release.apk`);
if (!require("node:fs").existsSync(out) || require("node:fs").statSync(out).mtimeMs < started - 2000) {
  console.error(`${out} is older than this build: it is not what was just built.`);
  process.exit(1);
}
const aligned = spawnSync("node", [path.join(root, "tools", "check-16kb.cjs"), out], {
  stdio: "inherit",
});
if (aligned.status !== 0) process.exit(aligned.status ?? 1);

// **Which manifest went in.** The test APK must have no notification
// listener, or Play Protect refuses it on the owner's phone and nothing here
// would say so; the whole app must still have one, or busy replies are gone.
// Read from the built file with aapt2, not from the Gradle switch.
let landed = out;
if (!bundle) {
  const fs = require("node:fs");
  const sdk = process.env.ANDROID_HOME ?? process.env.ANDROID_SDK_ROOT;
  const tools = sdk ? path.join(sdk, "build-tools") : null;
  const versions = tools && fs.existsSync(tools)
    ? fs.readdirSync(tools).sort((a, b) => a.localeCompare(b, "en", { numeric: true }))
    : [];
  const aapt2 = versions.length ? path.join(tools, versions[versions.length - 1], "aapt2") : null;
  if (!aapt2 || !fs.existsSync(aapt2)) {
    console.error("aapt2 not found under ANDROID_HOME/build-tools; cannot check the manifest.");
    process.exit(1);
  }
  const tree = execFileSync(aapt2, ["dump", "xmltree", "--file", "AndroidManifest.xml", out], {
    encoding: "utf8",
    maxBuffer: 64 * 1024 * 1024,
  });
  const listens = tree.includes("android.service.notification.NotificationListenerService");
  if (sideload && listens) {
    console.error("The test APK still declares the notification listener; Play Protect would refuse it.");
    process.exit(1);
  }
  if (!sideload && !listens) {
    console.error("The full APK has no notification listener; busy replies would be gone.");
    process.exit(1);
  }
  // **Nor anything else Play Protect is known to refuse** (8 Dec 2026): the
  // three other permissions Google names, and SEND_SMS, which Google does
  // not name but which the 7 Dec test APK still declared when the owner's
  // phone refused it. A library can merge any of these in unseen.
  const refused = [
    "android.permission.SEND_SMS",
    "android.permission.RECEIVE_SMS",
    "android.permission.READ_SMS",
    "android.permission.BIND_ACCESSIBILITY_SERVICE",
  ].filter((name) => tree.includes(`"${name}"`));
  if (sideload && refused.length) {
    console.error(`The test APK still declares ${refused.join(", ")}; Play Protect would refuse it.`);
    process.exit(1);
  }
  // The assistant is the one service bound with BIND_VOICE_INTERACTION; the
  // recognizer's action also appears in <queries>, so it is not the test.
  const assists = tree.includes('"android.permission.BIND_VOICE_INTERACTION"');
  if (quiet && assists) {
    console.error("The no-assistant APK still declares the assistant.");
    process.exit(1);
  }
  if (!sideload && !assists) {
    console.error("The full APK has no assistant; a long press of the power button would be gone.");
    process.exit(1);
  }
  if (!sideload && !tree.includes('"android.permission.SEND_SMS"')) {
    console.error("The full APK does not declare SEND_SMS; a text Saekhi sends itself would be gone.");
    process.exit(1);
  }
  if (sideload) {
    landed = out.replace(/\.apk$/, quiet ? "-sideload-no-assistant.apk" : "-sideload.apk");
    fs.copyFileSync(out, landed);
  }
  console.log(sideload
    ? "\nNo notification listener, no SMS permission: none of what Play Protect's India block is known to refuse." +
      (quiet ? "\nAnd no phone's-assistant service." : "")
    : "\nThe whole app, notification listener and assistant included.");
}
console.log(`\n${bundle ? "Bundle" : "APK"}: ${landed}`);
