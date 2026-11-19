// The connector host, driven end to end with the real core (ADR-0089 §5).
//
//   node connect/test/host.cjs
//
// Needs the nodejs-target build of the core in target/wasm-nodetest - see
// extension/test/smoke.cjs for the command. It plays all three parts:
//
//   - the phone: a real Brain over the real syllabus, a reader who studied
//     and wrote something, both connectors opened with the core's own op
//     builder, and each copy sealed with the core's own sealing;
//   - the host: `handler.mjs` exactly as the Worker runs it, over a Map
//     standing in for Workers KV;
//   - the AI app: MCP over HTTP - initialize, tools/list, tools/call - as a
//     connector in Claude sends it.
//
// Every check prints, and the process exits non-zero on the first failure.

const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

const root = path.join(__dirname, "..", "..");
const core = require(path.join(root, "target", "wasm-nodetest", "brain.js"));

let failed = 0;
let passed = 0;
function check(what, ok, detail = "") {
  if (ok) {
    passed++;
    console.log(`  ok   ${what}`);
  } else {
    failed++;
    console.log(`  FAIL ${what}${detail ? `\n       ${detail}` : ""}`);
  }
}

const hex = (bytes) => crypto.randomBytes(bytes).toString("hex");
const NOW = 1_700_000_000_000 + 3 * 86_400_000;

/** Every bundle in content/, joined, as a phone following everything holds them. */
function syllabus() {
  const dir = path.join(root, "content");
  const joined = { format: 1, concepts: [], edges: [], cards: [], exams: [] };
  const prose = [];
  for (const file of fs.readdirSync(dir).filter((f) => f.endsWith(".json")).sort()) {
    const bundle = JSON.parse(fs.readFileSync(path.join(dir, file), "utf8"));
    for (const key of ["concepts", "edges", "cards", "exams"]) joined[key].push(...(bundle[key] || []));
    for (const c of bundle.concepts || []) if (c.explanation) prose.push(c.explanation.slice(0, 40));
    for (const k of bundle.cards || []) for (const t of [k.prompt, k.answer]) if (t && t.length >= 12) prose.push(t);
  }
  return { json: JSON.stringify(joined), prose };
}

/** The phone: a reader three days into GMAT, with a note and a saved page. */
function phone(content) {
  const brain = new core.Brain();
  brain.loadContent(content);
  const record = (op) => brain.append(op);
  record(core.examChosenOp("op-exam", 1_700_000_000_000, "gmat"));
  ["gq-int-01", "gq-int-02"].forEach((card, n) => {
    for (const op of JSON.parse(brain.reviewOps(`op-r${n}`, 1_700_000_100_000 + n, card, 3, 4000))) {
      record(JSON.stringify(op));
    }
  });
  record(core.conceptReadOp("op-read", 1_700_000_200_000, "quant/arithmetic/primes"));
  // The browser build writes no notes, so these are the core's own op shape,
  // exactly as `brain_wire::note_save_ops` produces it on the phone.
  const op = (id, at, kind) => JSON.stringify({ id, at, kind });
  record(op("op-note", 1_700_000_300_000, { op: "note_created", note: "note-1" }));
  record(op("op-title", 1_700_000_300_001, { op: "note_titled", note: "note-1", title: "Primes, my way" }));
  record(
    op("op-block", 1_700_000_300_002, {
      op: "block_upserted",
      note: "note-1",
      block: "block-1",
      parent: null,
      order: 0,
      text: "Every number breaks into primes one way only.",
    }),
  );
  record(core.captureSavedOp("op-save", 1_700_000_400_000, "cap-1", "https://example.test/primes", "A page about primes I kept", "article", "hash-1", 900, undefined));
  for (const which of ["studied", "notes", "day"]) record(core.connectorAllowedOp(`op-${which}`, 1_700_000_500_000, which, true));
  return brain;
}

/** A Map with the three methods of Workers KV the host uses. */
function kv() {
  const map = new Map();
  return {
    map,
    get: async (k) => (map.has(k) ? map.get(k) : null),
    put: async (k, v) => void map.set(k, v),
    delete: async (k) => void map.delete(k),
  };
}

async function main() {
  const { pathToFileURL } = require("url");
  const handler = pathToFileURL(path.join(root, "connect", "src", "handler.mjs")).href;
  const { connectHost } = await import(handler);
  const { json: content, prose } = syllabus();
  const brain = phone(content);
  const store = kv();
  const host = connectHost({ brain: core, store, now: () => NOW });
  const at = (p) => `https://11x-connect.example.workers.dev${p}`;

  // One secret per connector for reading, one for writing - minted by the phone.
  const secrets = {
    studied: { read: hex(32), write: hex(32) },
    notes: { read: hex(32), write: hex(32) },
    day: { read: hex(32), write: hex(32) },
  };
  const slot = (which) => JSON.parse(core.lendSlot(secrets[which].read)).slot;

  async function publish(which, copy, write = secrets[which].write, method = "PUT") {
    const sealed = JSON.parse(core.lendSeal(secrets[which].read, hex(24), copy));
    return host.fetch(
      new Request(at(`/copy/${sealed.slot}`), {
        method,
        headers: { authorization: `Bearer ${write}`, "content-type": "application/json" },
        body: method === "PUT" ? JSON.stringify({ kind: which, body: sealed.body }) : undefined,
      }),
    );
  }

  let id = 0;
  async function rpc(which, method, params, secret = secrets[which].read) {
    const response = await host.fetch(
      new Request(at(`/mcp/${which}/${secret}`), {
        method: "POST",
        headers: { "content-type": "application/json", accept: "application/json, text/event-stream" },
        body: JSON.stringify({ jsonrpc: "2.0", id: ++id, method, params }),
      }),
    );
    return { status: response.status, body: await response.json() };
  }

  console.log("publishing");
  const studied = brain.studied(NOW);
  const written = brain.written(NOW);
  check("the core lends both, the reader having opened both", studied !== "null" && written !== "null");
  check("a first publish is accepted", (await publish("studied", studied)).status === 204);
  check("so is the notes connector's", (await publish("notes", written)).status === 204);

  const stored = [...store.map.values()].join("\n");
  check("the store holds no name the reader would recognise", !/GMAT Focus|Integers|Primes, my way/.test(stored), stored.slice(0, 200));
  check("and neither read secret", !stored.includes(secrets.studied.read) && !stored.includes(secrets.notes.read));
  check("nor either write secret, only its proof", !stored.includes(secrets.studied.write) && !stored.includes(secrets.notes.write));

  check("publishing with no write secret is refused", (await publish("studied", studied, "")).status === 401);
  check("another phone cannot overwrite the copy", (await publish("studied", studied, hex(32))).status === 403);
  check("the same phone can refresh it", (await publish("studied", studied)).status === 204);

  console.log("an AI app, as Claude connects");
  const init = await rpc("studied", "initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "claude", version: "1" } });
  check("initialize answers with the version asked for", init.body.result?.protocolVersion === "2025-06-18", JSON.stringify(init.body));
  check("and says the server has tools", !!init.body.result?.capabilities?.tools);
  const older = await rpc("studied", "initialize", { protocolVersion: "2025-03-26" });
  check("an older client is answered in its own version", older.body.result?.protocolVersion === "2025-03-26");

  const note = await host.fetch(new Request(at(`/mcp/studied/${secrets.studied.read}`), { method: "POST", body: JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" }) }));
  check("a notification is accepted with no body", note.status === 202);

  const listed = await rpc("studied", "tools/list", {});
  const names = listed.body.result.tools.map((t) => t.name);
  check("the study connector offers its two tools and no others", JSON.stringify(names) === '["what_i_studied","how_am_i_doing_with"]', JSON.stringify(names));
  check("every tool is marked read-only", listed.body.result.tools.every((t) => t.annotations.readOnlyHint === true));

  const summary = await rpc("studied", "tools/call", { name: "what_i_studied", arguments: {} });
  const said = summary.body.result.content[0].text;
  check("what_i_studied names the path", said.includes("GMAT Focus"), said.slice(0, 300));
  check("and the concepts met, with their standing", /Integers: \w+, recall \d+%/.test(said), said);
  check("and says how old the copy is", said.startsWith("As of "));
  check("and hands the structured copy along", summary.body.result.structuredContent?.paths?.length === 1);
  const leaked = prose.filter((t) => said.includes(t) || JSON.stringify(summary.body).includes(t));
  check("no syllabus prose reaches the app", leaked.length === 0, leaked[0]);

  const one = await rpc("studied", "tools/call", { name: "how_am_i_doing_with", arguments: { concept: "prime" } });
  check("one concept can be looked up by part of its name", one.body.result.content[0].text.includes("Prime numbers: seen, not reviewed yet"), one.body.result.content[0].text);

  const wrongTool = await rpc("studied", "tools/call", { name: "read_note", arguments: { title: "x" } });
  check("the study address cannot reach the notes' tools", wrongTool.body.error?.code === -32602);

  console.log("the notes connector");
  const notes = await rpc("notes", "tools/call", { name: "read_note", arguments: { title: "primes, my way" } });
  check("a note comes back as written", notes.body.result.content[0].text.includes("Every number breaks into primes one way only."), notes.body.result.content[0].text);
  const saved = await rpc("notes", "tools/call", { name: "what_i_saved", arguments: {} });
  check("saved pages by title and address", saved.body.result.content[0].text.includes('"A page about primes I kept" <https://example.test/primes>'));
  const crossed = await rpc("notes", "tools/call", { name: "what_i_studied", arguments: {} });
  check("the notes address cannot reach the study tools", crossed.body.error?.code === -32602);

  console.log("the day (ADR-0175)");
  const dayCopy = brain.dayCopy(NOW, 330, "{}");
  check("the core lends the day, the reader having opened it", dayCopy !== "null");
  check("the day is published", (await publish("day", dayCopy)).status === 204);
  const dayTools = await rpc("day", "tools/list", {});
  check(
    "the day address lists the three day tools",
    JSON.stringify(dayTools.body.result.tools.map((t) => t.name)) === JSON.stringify(["my_day", "my_week", "whats_due"]),
  );
  const dayInit = await rpc("day", "initialize", { protocolVersion: "2025-06-18" });
  check("it calls itself Saekhi — my day", dayInit.body.result.serverInfo.title === "Saekhi — my day");
  const today = await rpc("day", "tools/call", { name: "my_day", arguments: {} });
  check("my_day says today and how old the copy is", /^As of .*\n\nToday is /.test(today.body.result.content[0].text), today.body.result.content[0].text);
  const week = await rpc("day", "tools/call", { name: "my_week", arguments: {} });
  check("my_week has a line for each of seven days", (week.body.result.content[0].text.match(/^- /gm) ?? []).length === 7, week.body.result.content[0].text);
  const due = await rpc("day", "tools/call", { name: "whats_due", arguments: {} });
  check("whats_due answers", typeof due.body.result.content[0].text === "string" && !due.body.result.isError);
  const dayCrossed = await rpc("day", "tools/call", { name: "my_notes", arguments: {} });
  check("the day address cannot reach the notes tools", dayCrossed.body.error?.code === -32602);

  console.log("addresses that are not the reader's");
  const stranger = await rpc("studied", "tools/call", { name: "what_i_studied", arguments: {} }, hex(32));
  check("a made-up address finds nothing", stranger.body.result?.isError === true && /Nothing is shared/.test(stranger.body.result.content[0].text));
  const swapped = await rpc("notes", "tools/call", { name: "my_notes", arguments: {} }, secrets.studied.read);
  check("a study address used as a notes address finds nothing", swapped.body.result?.isError === true);
  const get = await host.fetch(new Request(at(`/mcp/studied/${secrets.studied.read}`)));
  check("GET is refused - there is no stream", get.status === 405);

  console.log("turning a connector off");
  check("another phone cannot delete it", (await publish("notes", "", hex(32), "DELETE")).status === 403);
  check("the phone that published it can", (await publish("notes", "", secrets.notes.write, "DELETE")).status === 204);
  check("and the copy is gone from the store", !store.map.has(slot("notes")));
  const after = await rpc("notes", "tools/call", { name: "my_notes", arguments: {} });
  check("the app is told plainly that nothing is shared", after.body.result?.isError === true && /turned this connector off/.test(after.body.result.content[0].text));

  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
