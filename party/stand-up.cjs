#!/usr/bin/env node
// Stands the party host up on Cloudflare, once (ADR-0096).
//
//   node party/stand-up.cjs
//
// Runs from anywhere in the repository. Needs Node 18+, a Cloudflare account
// (the free plan is enough), and a free Brevo account (brevo.com) with the
// address you want sign-in codes to come from verified in it - Brevo's free
// plan sends 300 emails a day and needs no domain of your own. It does six
// things and says each one:
//
//   1. logs in to Cloudflare if this machine is not already (a browser opens);
//   2. makes the D1 database, or finds the one made last time, and writes its
//      id into party/wrangler.jsonc;
//   3. makes the tables (safe to repeat: every one is `if not exists`);
//   4. asks for the Brevo key and the sender's address, and stores the key as a
//      Worker secret (never in a file) - skipped if it is already set;
//   5. deploys the Worker;
//   6. asks the deployed address whether it answers.
//
// Safe to run again: it finds what exists rather than making a second one.

const { spawnSync } = require("child_process");
const fs = require("fs");
const path = require("path");
const readline = require("readline");

const here = __dirname;
const config = path.join(here, "wrangler.jsonc");
const PLACEHOLDER = "PASTE-THE-ID-FROM-wrangler-d1-create-HERE";
const WRANGLER = ["--yes", "wrangler@4"];

function wrangler(args, { quiet = false, input } = {}) {
  const run = spawnSync("npx", [...WRANGLER, ...args], {
    cwd: here,
    shell: process.platform === "win32",
    encoding: "utf8",
    input,
    stdio: input !== undefined ? ["pipe", "pipe", "pipe"] : quiet ? ["inherit", "pipe", "pipe"] : ["inherit", "pipe", "inherit"],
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

function ask(question) {
  const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
  return new Promise((resolve) => rl.question(question, (answer) => (rl.close(), resolve(answer.trim()))));
}

async function main() {
  step(1, "Cloudflare account");
  let who = wrangler(["whoami"], { quiet: true });
  if (/not authenticated/i.test(who.out)) {
    console.log("   Not logged in on this machine. A browser window opens - allow it, then come back.");
    const login = spawnSync("npx", [...WRANGLER, "login"], { cwd: here, shell: process.platform === "win32", stdio: "inherit" });
    if (login.status !== 0) fail("the Cloudflare login did not finish.");
    who = wrangler(["whoami"], { quiet: true });
  }
  if (/not authenticated/i.test(who.out)) fail("still not logged in to Cloudflare.");
  console.log("   Logged in.");

  step(2, "The database (D1)");
  let text = fs.readFileSync(config, "utf8");
  if (text.includes(PLACEHOLDER)) {
    let id = findDatabase();
    if (!id) {
      const made = wrangler(["d1", "create", "11x-party"], { quiet: true });
      const match = /"?database_id"?\s*[:=]\s*"([0-9a-f-]{36})"/.exec(made.out);
      id = match ? match[1] : findDatabase();
      if (!id) fail(`could not make the database:\n${made.out}`);
      console.log(`   Made it: ${id}`);
    } else {
      console.log(`   Found the one made before: ${id}`);
    }
    text = text.replace(PLACEHOLDER, id);
    fs.writeFileSync(config, text);
    console.log("   Written into party/wrangler.jsonc (commit that change - the id is not a secret).");
  } else {
    console.log("   Already in party/wrangler.jsonc.");
  }

  step(3, "The tables");
  const tables = wrangler(["d1", "execute", "11x-party", "--remote", "--yes", "--file", "schema.sql"], { quiet: true });
  if (!tables.ok) fail(`the tables were not made:\n${tables.out}`);
  console.log("   Made, or already there.");

  step(4, "Sending sign-in codes (Brevo)");
  const secrets = wrangler(["secret", "list"], { quiet: true });
  text = fs.readFileSync(config, "utf8");
  const fromSet = /"MAIL_FROM":\s*"[^"]+@[^"]+"/.test(text);
  if (/MAIL_KEY/.test(secrets.out) && fromSet) {
    console.log("   Already set.");
  } else {
    console.log("   In Brevo: Settings -> SMTP & API -> API keys -> Generate a new API key.");
    console.log("   And Senders & IP -> Senders: the address codes come from must be verified there.");
    const key = await ask("   Paste the Brevo API key (it is stored as a Worker secret, not in a file): ");
    if (!key) fail("no key given.");
    const from = await ask("   The verified sender address (for example you@gmail.com): ");
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(from)) fail("that is not an email address.");
    text = text.replace(/"MAIL_FROM":\s*"[^"]*"/, `"MAIL_FROM": "${from}"`);
    fs.writeFileSync(config, text);
    const put = wrangler(["secret", "put", "MAIL_KEY"], { input: `${key}\n`, quiet: true });
    if (!put.ok && !/Creating the secret/i.test(put.out)) {
      console.log("   (The Worker may not exist yet; the secret is set again after the deploy.)");
    }
    process.env.__PARTY_MAIL_KEY = key;
  }

  step(5, "Deploying the Worker");
  const deployed = wrangler(["deploy"]);
  if (!deployed.ok) fail("the deploy did not succeed - the output above says why.");
  if (process.env.__PARTY_MAIL_KEY) {
    wrangler(["secret", "put", "MAIL_KEY"], { input: `${process.env.__PARTY_MAIL_KEY}\n`, quiet: true });
  }
  const url = (/https:\/\/[a-z0-9.-]+\.workers\.dev/.exec(deployed.out) || [])[0];
  if (!url) fail("deployed, but the output did not name an address. Look for it in the Cloudflare dashboard.");

  step(6, "Asking it whether it answers");
  let answer = "";
  for (let attempt = 0; attempt < 6 && !answer.includes("Nogging party"); attempt++) {
    try {
      answer = await (await fetch(url)).text();
    } catch {
      answer = "";
    }
    if (!answer.includes("Nogging party")) await new Promise((r) => setTimeout(r, 3000));
  }
  if (!answer.includes("Nogging party")) fail(`${url} did not answer yet. Try it in a browser in a minute.`);

  console.log(`\nDone. The party host is live at:\n\n   ${url}\n`);
  console.log("Build the app with it, beside the other two addresses:\n");
  console.log(
    "   flutter build apk --release --target-platform android-arm64 \\\n" +
      "     --dart-define=BRAIN_CONTENT_URL=https://11x.jhajhria2112.workers.dev/content \\\n" +
      "     --dart-define=BRAIN_CONNECT_URL=https://11x-connect.jhajhria2112.workers.dev \\\n" +
      `     --dart-define=BRAIN_PARTY_URL=${url}\n`,
  );
}

/** The database made by an earlier run, if there is one. */
function findDatabase() {
  const listed = wrangler(["d1", "list", "--json"], { quiet: true });
  const start = listed.out.indexOf("[");
  if (start < 0) return null;
  try {
    const all = JSON.parse(listed.out.slice(start));
    const ours = all.find((db) => db.name === "11x-party");
    return ours ? ours.uuid || ours.database_id || null : null;
  } catch {
    return null;
  }
}

main().catch((error) => fail(error.message));
