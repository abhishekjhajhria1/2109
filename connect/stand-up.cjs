#!/usr/bin/env node
// Stands the connector host up on Cloudflare, once (ADR-0089 §5).
//
//   node connect/stand-up.cjs
//
// Runs from anywhere in the repository. Needs Node 18+ and a Cloudflare account
// (the free plan is enough). It does four things and says each one:
//
//   1. logs in to Cloudflare if this machine is not already (a browser opens);
//   2. makes the KV namespace the sealed copies are kept in, or finds the one
//      made last time, and writes its id into connect/wrangler.jsonc;
//   3. deploys the Worker;
//   4. asks the deployed address whether it answers.
//
// Safe to run again: it finds what exists rather than making a second one.
// Nothing here touches the content host at the repository root.

const { spawnSync } = require("child_process");
const fs = require("fs");
const path = require("path");

const here = __dirname;
const config = path.join(here, "wrangler.jsonc");
const PLACEHOLDER = "PASTE-THE-ID-FROM-wrangler-kv-namespace-create-HERE";
const WRANGLER = ["--yes", "wrangler@4"];

function wrangler(args, { quiet = false } = {}) {
  const run = spawnSync("npx", [...WRANGLER, ...args], {
    cwd: here,
    shell: process.platform === "win32",
    encoding: "utf8",
    stdio: quiet ? ["inherit", "pipe", "pipe"] : ["inherit", "pipe", "inherit"],
  });
  if (!quiet && run.stdout) process.stdout.write(run.stdout);
  return { ok: run.status === 0, out: `${run.stdout || ""}${run.stderr || ""}` };
}

function step(n, what) {
  console.log(`\n${n}. ${what}`);
}

function fail(why) {
  console.error(`\nStopped: ${why}`);
  process.exit(1);
}

async function main() {
  step(1, "Cloudflare account");
  let who = wrangler(["whoami"], { quiet: true });
  if (/not authenticated/i.test(who.out)) {
    console.log("   Not logged in on this machine. A browser window opens - allow it, then come back.");
    const login = spawnSync("npx", [...WRANGLER, "login"], {
      cwd: here,
      shell: process.platform === "win32",
      stdio: "inherit",
    });
    if (login.status !== 0) fail("the Cloudflare login did not finish.");
    who = wrangler(["whoami"], { quiet: true });
  }
  if (/not authenticated/i.test(who.out)) fail("still not logged in to Cloudflare.");
  console.log("   Logged in.");

  step(2, "Where the sealed copies are kept (a KV namespace)");
  let text = fs.readFileSync(config, "utf8");
  if (text.includes(PLACEHOLDER)) {
    let id = findNamespace();
    if (!id) {
      const made = wrangler(["kv", "namespace", "create", "COPIES"], { quiet: true });
      const match = /"?id"?\s*[:=]\s*"([0-9a-f]{32})"/.exec(made.out);
      id = match ? match[1] : findNamespace();
      if (!id) fail(`could not make the namespace:\n${made.out}`);
      console.log(`   Made it: ${id}`);
    } else {
      console.log(`   Found the one made before: ${id}`);
    }
    text = text.replace(PLACEHOLDER, id);
    fs.writeFileSync(config, text);
    console.log("   Written into connect/wrangler.jsonc (commit that change - the id is not a secret).");
  } else {
    console.log("   Already in connect/wrangler.jsonc.");
  }

  step(3, "Deploying the Worker");
  const deployed = wrangler(["deploy"]);
  if (!deployed.ok) fail("the deploy did not succeed - the output above says why.");
  const url = (/https:\/\/[a-z0-9.-]+\.workers\.dev/.exec(deployed.out) || [])[0];
  if (!url) fail("deployed, but the output did not name an address. Look for it in the Cloudflare dashboard.");

  step(4, "Asking it whether it answers");
  let answer = "";
  for (let attempt = 0; attempt < 6 && !answer.includes("Nogging connector host"); attempt++) {
    try {
      answer = await (await fetch(url)).text();
    } catch {
      answer = "";
    }
    if (!answer.includes("Nogging connector host")) await new Promise((r) => setTimeout(r, 3000));
  }
  if (!answer.includes("Nogging connector host")) fail(`${url} did not answer yet. Try it in a browser in a minute.`);

  console.log(`\nDone. The connector host is live at:\n\n   ${url}\n`);
  console.log("Build the app with it, beside the content address:\n");
  console.log(
    "   flutter build apk --release --target-platform android-arm64 \\\n" +
      "     --dart-define=BRAIN_CONTENT_URL=https://11x.jhajhria2112.workers.dev/content \\\n" +
      `     --dart-define=BRAIN_CONNECT_URL=${url}\n`,
  );
}

/** The namespace made by an earlier run, if there is one. */
function findNamespace() {
  const listed = wrangler(["kv", "namespace", "list"], { quiet: true });
  const start = listed.out.indexOf("[");
  if (start < 0) return null;
  try {
    const all = JSON.parse(listed.out.slice(start));
    const ours = all.find((ns) => /11x-connect/.test(ns.title) && /COPIES/.test(ns.title));
    return ours ? ours.id : null;
  } catch {
    return null;
  }
}

main().catch((error) => fail(error.message));
