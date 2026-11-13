#!/usr/bin/env node
// Every native library in a built APK or bundle is 16 KB aligned (plan M04).
//
// Play refuses an app targeting Android 15+ whose .so files are not 16 KB
// aligned, and it checks every library, not only ours: ML Kit's text reader
// and Flutter's engine ship their own. A library is aligned when each of its
// LOAD segments asks for 0x4000 or more. For an APK, the zip itself must also
// keep uncompressed libraries on 16 KB boundaries (`zipalign -c -P 16`).
//
//   node tools/check-16kb.cjs app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
//   node tools/check-16kb.cjs app/build/app/outputs/bundle/release/app-release.aab
//
// Needs the Android SDK (ANDROID_HOME, or ANDROID_SDK_ROOT) with an NDK for
// llvm-readelf and build-tools for zipalign, which the release build needs
// anyway. Run by build-apk.cjs after every build.

"use strict";

const { execFileSync, spawnSync } = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

const target = process.argv[2];
if (!target || !fs.existsSync(target)) {
  console.error("usage: node tools/check-16kb.cjs <apk or aab>");
  process.exit(2);
}

const sdk = process.env.ANDROID_HOME ?? process.env.ANDROID_SDK_ROOT;
if (!sdk || !fs.existsSync(sdk)) {
  console.error("ANDROID_HOME is not set to the Android SDK; cannot check alignment.");
  process.exit(2);
}

/** The newest directory under [dir], or null. */
function newest(dir) {
  if (!fs.existsSync(dir)) return null;
  const names = fs.readdirSync(dir).sort((a, b) => a.localeCompare(b, "en", { numeric: true }));
  return names.length ? path.join(dir, names[names.length - 1]) : null;
}

const ndk = newest(path.join(sdk, "ndk"));
const prebuilt = ndk && newest(path.join(ndk, "toolchains", "llvm", "prebuilt"));
const readelf = prebuilt && path.join(prebuilt, "bin", "llvm-readelf");
if (!readelf || !fs.existsSync(readelf)) {
  console.error(`No llvm-readelf under ${path.join(sdk, "ndk")}; install an NDK.`);
  process.exit(2);
}

const scratch = fs.mkdtempSync(path.join(os.tmpdir(), "check-16kb-"));
let bad = 0;
let seen = 0;
try {
  // `unzip` keeps the paths; libraries live under lib/<abi>/ in an APK and
  // base/lib/<abi>/ in a bundle.
  const listed = execFileSync("unzip", ["-Z1", target], { encoding: "utf8" })
    .split("\n")
    .filter((name) => /(^|\/)lib\/[^/]+\/[^/]+\.so$/.test(name));
  if (listed.length === 0) {
    console.error(`No native libraries found in ${target}.`);
    process.exit(1);
  }
  execFileSync("unzip", ["-q", "-o", target, ...listed, "-d", scratch]);
  for (const name of listed) {
    seen += 1;
    const headers = execFileSync(readelf, ["-lW", path.join(scratch, name)], { encoding: "utf8" });
    const aligns = headers
      .split("\n")
      .filter((line) => line.trim().startsWith("LOAD"))
      .map((line) => Number.parseInt(line.trim().split(/\s+/).pop(), 16));
    const least = Math.min(...aligns);
    if (!(least >= 0x4000)) {
      bad += 1;
      console.error(`NOT 16 KB aligned: ${name} (LOAD align 0x${least.toString(16)})`);
    }
  }
} finally {
  fs.rmSync(scratch, { recursive: true, force: true });
}

if (target.endsWith(".apk")) {
  const tools = newest(path.join(sdk, "build-tools"));
  const zipalign = tools && path.join(tools, "zipalign");
  if (zipalign && fs.existsSync(zipalign)) {
    const zip = spawnSync(zipalign, ["-c", "-P", "16", "4", target], { encoding: "utf8" });
    if (zip.status !== 0) {
      bad += 1;
      console.error(`zipalign -c -P 16 failed:\n${zip.stdout}${zip.stderr}`);
    }
  } else {
    console.error("No zipalign in build-tools; the zip's own alignment was not checked.");
    bad += 1;
  }
}

if (bad > 0) {
  console.error(`\n${bad} problem(s) in ${seen} libraries. Play will refuse this build.`);
  process.exit(1);
}
console.log(`16 KB aligned: all ${seen} native libraries in ${path.basename(target)}.`);
