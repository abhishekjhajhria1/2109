#!/usr/bin/env node
// Puts Saekhi's three servers on Cloudflare (ADR-0148): Horizon's relay
// (ADR-0147), the connector host (ADR-0089) and the party host (ADR-0096).
//
// Run by `.github/workflows/deploy-hosts.yml`, so the owner needs no Rust, no
// wasm-pack and no terminal: the connector and party hosts run the core's
// WASM build, and GitHub builds it right before this runs. It works the same
// from a computer that has built `extension/vendor/brain/` itself.
//
//   node tools/deploy-hosts.cjs                  # all three
//   node tools/deploy-hosts.cjs connect party    # some
//
// Needs `npm ci --prefix horizon` (its pinned Wrangler deploys all three) and:
//
//   CLOUDFLARE_API_TOKEN   a token that may edit Workers, KV and D1
//   CLOUDFLARE_ACCOUNT_ID  optional when the token reaches one account
//   PARTY_MAIL_FROM        optional: the address sign-in codes come from, in
//                          place of `MAIL_FROM` in party/wrangler.jsonc
//
// For each server it finds the store that server keeps (a KV namespace or a D1
// database) by name, makes it if it is missing, deploys, and asks the address
// whether it answers. Safe to run again: it never makes a second store. Keys
// (a model's key for Horizon, the mail key) are never handled here; they are
// Worker secrets the owner adds in Cloudflare's dashboard, and this only says
// which are still missing.

"use strict";

const { spawnSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");

const root = path.resolve(__dirname, "..");
// Both overridable, as Wrangler's own variable is, so a computer with Wrangler
// installed elsewhere (or a test) can point them somewhere else.
const wrangler = process.env.WRANGLER ?? path.join(root, "horizon", "node_modules", ".bin", "wrangler");
const API = process.env.CLOUDFLARE_API_BASE_URL ?? "https://api.cloudflare.com/client/v4";

const HOSTS = {
  horizon: {
    dir: "horizon",
    worker: "saekhi-horizon",
    store: { kind: "kv", binding: "HORIZON", title: "saekhi-horizon-HORIZON" },
    placeholder: "PASTE-THE-ID-FROM-wrangler-kv-namespace-create-HERE",
    answers: '"name":"Saekhi Horizon"',
    // Which key it needs depends on its provider (ADR-0149): see secretsFor.
    secrets: [],
    wasm: false,
  },
  connect: {
    dir: "connect",
    worker: "11x-connect",
    store: { kind: "kv", binding: "COPIES", title: "11x-connect-COPIES" },
    placeholder: "PASTE-THE-ID-FROM-wrangler-kv-namespace-create-HERE",
    answers: "Saekhi connector host",
    secrets: [],
    wasm: true,
  },
  party: {
    dir: "party",
    worker: "11x-party",
    store: { kind: "d1", name: "11x-party" },
    placeholder: "PASTE-THE-ID-FROM-wrangler-d1-create-HERE",
    answers: '"host":"Saekhi party"',
    secrets: ["MAIL_KEY"],
    wasm: true,
  },
};

const summary = [];

function say(line = "") {
  console.log(line);
  summary.push(line);
}

function fail(why) {
  console.error(`\nStopped: ${why}`);
  writeSummary();
  process.exit(1);
}

function writeSummary() {
  if (process.env.GITHUB_STEP_SUMMARY) {
    fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${summary.join("\n")}\n`);
  }
}

/** One Cloudflare API call; the result, or a stop that says what was refused. */
async function cf(method, route, body) {
  const response = await fetch(`${API}${route}`, {
    method,
    headers: {
      authorization: `Bearer ${process.env.CLOUDFLARE_API_TOKEN}`,
      "content-type": "application/json",
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const answer = await response.json().catch(() => ({}));
  if (!response.ok || answer.success === false) {
    const why = (answer.errors ?? []).map((e) => `${e.code}: ${e.message}`).join("; ");
    fail(
      `Cloudflare refused ${method} ${route} (${response.status}${why ? `, ${why}` : ""}).\n` +
        "If it says the token lacks a permission, edit the token: it needs Workers Scripts, " +
        "Workers KV Storage and D1 set to Edit, and Workers AI (docs/runbooks/switch-on-the-servers.md).",
    );
  }
  return answer.result;
}

async function account() {
  if (process.env.CLOUDFLARE_ACCOUNT_ID) return process.env.CLOUDFLARE_ACCOUNT_ID;
  const accounts = await cf("GET", "/accounts?per_page=50");
  if (accounts.length !== 1) {
    fail(
      `the token reaches ${accounts.length} accounts; add the one to use as the ` +
        "CLOUDFLARE_ACCOUNT_ID secret (it is in the dashboard's address bar).",
    );
  }
  return accounts[0].id;
}

/** The KV namespace's id, made if missing. An older stand-up script named it
 * `<worker>-<binding>` too, so this finds what that made. */
async function kv(acct, { binding, title }, worker) {
  const all = await cf("GET", `/accounts/${acct}/storage/kv/namespaces?per_page=100`);
  const ours =
    all.find((ns) => ns.title === title) ??
    all.find((ns) => ns.title.includes(worker) && ns.title.includes(binding));
  if (ours) return { id: ours.id, made: false };
  const made = await cf("POST", `/accounts/${acct}/storage/kv/namespaces`, { title });
  return { id: made.id, made: true };
}

async function d1(acct, { name }) {
  const all = await cf("GET", `/accounts/${acct}/d1/database?name=${encodeURIComponent(name)}`);
  const ours = all.find((db) => db.name === name);
  if (ours) return { id: ours.uuid, made: false };
  const made = await cf("POST", `/accounts/${acct}/d1/database`, { name });
  return { id: made.uuid, made: true };
}

function run(dir, args, input) {
  const result = spawnSync(wrangler, args, {
    cwd: path.join(root, dir),
    encoding: "utf8",
    input,
    env: process.env,
  });
  const out = `${result.stdout ?? ""}${result.stderr ?? ""}`;
  return { ok: result.status === 0, out };
}

async function answers(url, marker) {
  for (let attempt = 0; attempt < 8; attempt++) {
    try {
      const text = await (await fetch(url)).text();
      if (text.includes(marker)) return true;
    } catch {
      // Not yet: a new workers.dev address can take a few seconds.
    }
    await new Promise((resolve) => setTimeout(resolve, 4000));
  }
  return false;
}

async function deploy(acct, name) {
  const host = HOSTS[name];
  say(`\n### ${host.worker}`);

  if (host.wasm && !fs.existsSync(path.join(root, "extension/vendor/brain/brain_bg.wasm"))) {
    fail(
      `${name} runs the core's WASM build, and extension/vendor/brain/ is empty. ` +
        "The workflow builds it; on a computer, extension/README.md has the wasm-pack command.",
    );
  }

  const store =
    host.store.kind === "kv" ? await kv(acct, host.store, host.worker) : await d1(acct, host.store);
  say(`- Store: ${store.made ? "made" : "found"} (${store.id})`);

  // The id goes into this checkout's config only. It is found by name on
  // every run, so the committed placeholder never goes stale.
  const config = path.join(root, host.dir, "wrangler.jsonc");
  const text = fs.readFileSync(config, "utf8");
  if (text.includes(host.placeholder)) fs.writeFileSync(config, text.replace(host.placeholder, store.id));

  if (host.store.kind === "d1") {
    const tables = run(host.dir, ["d1", "execute", host.store.name, "--remote", "--yes", "--file", "schema.sql"]);
    if (!tables.ok) fail(`the party tables were not made:\n${tables.out}`);
    say("- Tables: made, or already there");
  }

  const args = ["deploy"];
  if (name === "party" && process.env.PARTY_MAIL_FROM) {
    args.push("--var", `MAIL_FROM:${process.env.PARTY_MAIL_FROM}`);
  }
  const deployed = run(host.dir, args);
  if (!deployed.ok) fail(`${host.worker} did not deploy:\n${deployed.out}`);
  const url = (/https:\/\/[a-z0-9.-]+\.workers\.dev/.exec(deployed.out) ?? [])[0];
  if (!url) fail(`${host.worker} deployed, but Wrangler named no address:\n${deployed.out}`);
  say(`- Address: ${url}`);

  say(`- Answers: ${(await answers(url, host.answers)) ? "yes" : "not yet - open the address in a minute"}`);

  const secrets = name === "horizon" ? horizonSecrets(text) : host.secrets;
  if (name === "horizon") {
    say(`- Answers from: ${(/"HORIZON_PROVIDER":\s*"([^"]*)"/.exec(text) ?? [])[1] || "anthropic"}, ` +
      `${(/"HORIZON_MODEL":\s*"([^"]*)"/.exec(text) ?? [])[1] || "its default model"}`);
  }
  if (secrets.length > 0) {
    const listed = run(host.dir, ["secret", "list"]);
    const missing = secrets.filter((secret) => !listed.out.includes(secret));
    say(
      missing.length === 0
        ? `- Secrets: ${secrets.join(", ")} set`
        : `- **Still to do:** add the secret ${missing.join(", ")} to ${host.worker} ` +
            "in Cloudflare (Workers & Pages, the Worker, Settings, Variables and Secrets)",
    );
  }
  if (name === "party") {
    const from = process.env.PARTY_MAIL_FROM || (/"MAIL_FROM":\s*"([^"]*)"/.exec(text) ?? [])[1] || "";
    say(`- Sign-in codes come from: ${from || "**nobody yet: MAIL_FROM is empty**"}`);
  }
}

/** The key Horizon's provider needs, read from its config (ADR-0149):
 * Cloudflare's own models need none, and a server of Saekhi's own may not. */
function horizonSecrets(config) {
  const provider = (/"HORIZON_PROVIDER":\s*"([^"]*)"/.exec(config) ?? [])[1] || "anthropic";
  return { anthropic: ["ANTHROPIC_API_KEY"], xai: ["XAI_API_KEY"] }[provider] ?? [];
}

async function main() {
  if (!process.env.CLOUDFLARE_API_TOKEN) fail("CLOUDFLARE_API_TOKEN is not set.");
  if (!fs.existsSync(wrangler)) fail("Wrangler is not installed: run `npm ci --prefix horizon` first.");

  const asked = process.argv.slice(2).filter((word) => word !== "all");
  const unknown = asked.filter((name) => !(name in HOSTS));
  if (unknown.length > 0) fail(`no server called ${unknown.join(", ")}; the three are ${Object.keys(HOSTS).join(", ")}.`);
  const names = asked.length > 0 ? asked : Object.keys(HOSTS);

  const acct = await account();
  // Wrangler reads these two; the account may have been found just now.
  process.env.CLOUDFLARE_ACCOUNT_ID = acct;

  say("## Saekhi's servers");
  for (const name of names) await deploy(acct, name);
  writeSummary();
}

main().catch((error) => fail(error.message));
