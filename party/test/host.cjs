// The party host, driven end to end with the real core (ADR-0096).
//
//   node party/test/host.cjs
//
// Needs the nodejs build of the core in target/wasm-nodetest (the command is
// in extension/test/smoke.cjs) and Node 22 or later, for `node:sqlite`, which
// stands in for D1 here: the same SQL, the same schema file, run by the same
// engine D1 is built on.
//
// It plays five readers on five phones:
//
//   - Asha and Bilal, who study together (a code for one person);
//   - Gita, Asha's guardian, who sees Asha and shares nothing back;
//   - Chen, Dev and Asha, a group of three, every one with every other;
//
// and checks what each of them - and anybody reading this host's database -
// can and cannot see. Every check prints, and the process exits non-zero on
// the first run with a failure.

const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const { DatabaseSync } = require("node:sqlite");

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
let clock = 1_790_380_800_000; // Saturday 26 September 2026, 00:00 UTC
const ORIGIN = "https://11x-party.example.workers.dev";

/** D1's surface, over node:sqlite: prepare, bind, first, all, run, batch. */
function d1(file) {
  const db = new DatabaseSync(":memory:");
  db.exec(fs.readFileSync(file, "utf8"));
  const statement = (sql, args = []) => ({
    sql,
    args,
    bind: (...more) => statement(sql, more),
    first: async () => db.prepare(sql).get(...args) ?? null,
    all: async () => ({ results: db.prepare(sql).all(...args) }),
    run: async () => {
      db.prepare(sql).run(...args);
      return { success: true };
    },
  });
  return {
    raw: db,
    prepare: (sql) => statement(sql),
    batch: async (list) => {
      db.exec("begin");
      try {
        for (const s of list) db.prepare(s.sql).run(...s.args);
        db.exec("commit");
      } catch (e) {
        db.exec("rollback");
        throw e;
      }
      return list.map(() => ({ success: true }));
    },
  };
}

/** A phone: its own core over GMAT, a party key, and a session with the host. */
function phone(name, content) {
  const brain = new core.Brain();
  brain.loadContent(content);
  const secret = hex(32);
  const key = JSON.parse(core.partyKey(secret));
  return { name, brain, secret, public: key.public, token: null, id: null };
}

async function main() {
  const { pathToFileURL } = require("url");
  const { partyHost } = await import(pathToFileURL(path.join(root, "party", "src", "handler.mjs")).href);
  const db = d1(path.join(root, "party", "schema.sql"));
  const sent = [];
  // What the mail service says; null while it is sending.
  let mailDown = null;
  const mail = {
    send: async (m) => {
      if (mailDown) throw new Error(mailDown);
      sent.push(m);
    },
  };
  const host = partyHost({ brain: core, db, mail, origin: ORIGIN, now: () => clock });
  const content = fs.readFileSync(path.join(root, "content", "gmat-quant.json"), "utf8");
  const answers = [];

  async function call(who, method, route, body) {
    const headers = { "content-type": "application/json" };
    if (who?.token) headers.authorization = `Bearer ${who.token}`;
    const response = await host.fetch(
      new Request(`${ORIGIN}${route}`, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) }),
    );
    const text = await response.text();
    answers.push(text);
    let json = null;
    try {
      json = JSON.parse(text);
    } catch {
      json = text;
    }
    return { status: response.status, json };
  }

  async function signIn(p, email) {
    await call(null, "POST", "/v1/sign-in", { email });
    const code = /(\d{6}) is your Saekhi code/.exec(sent[sent.length - 1].subject)[1];
    const r = await call(null, "POST", "/v1/sign-in/verify", { email, code });
    p.token = r.json.token;
    p.id = r.json.reader;
    await call(p, "PUT", "/v1/key", { public: p.public });
  }

  console.log("signing in");
  const asha = phone("Asha", content);
  {
    const bad = await call(null, "POST", "/v1/sign-in", { email: "not an address" });
    check("an address that is not one is refused", bad.status === 400);
    const r = await call(null, "POST", "/v1/sign-in", { email: "Asha@Example.test" });
    check("a code is mailed", r.status === 200 && sent.length === 1 && sent[0].to === "asha@example.test");
    const code = /(\d{6})/.exec(sent[0].subject)[1];
    check("the mail says the email is never shown to anybody", /never shows your email/.test(sent[0].text));
    const wrong = await call(null, "POST", "/v1/sign-in/verify", { email: "asha@example.test", code: code === "000000" ? "111111" : "000000" });
    check("a wrong code is refused", wrong.status === 401);
    const right = await call(null, "POST", "/v1/sign-in/verify", { email: "ASHA@example.test", code });
    check("the right code signs in, whatever the case of the address", right.status === 200 && /^[0-9a-f]{64}$/.test(right.json.token));
    asha.token = right.json.token;
    asha.id = right.json.reader;
    const again = await call(null, "POST", "/v1/sign-in/verify", { email: "asha@example.test", code });
    check("a code works once", again.status === 401);
    for (let i = 0; i < 5; i++) await call(null, "POST", "/v1/sign-in", { email: "flood@example.test" });
    const sixth = await call(null, "POST", "/v1/sign-in", { email: "flood@example.test" });
    check("the sixth code in an hour is refused", sixth.status === 429);
    await call(null, "POST", "/v1/sign-in", { email: "late@example.test" });
    const lateCode = /(\d{6})/.exec(sent[sent.length - 1].subject)[1];
    clock += 11 * 60 * 1000;
    const late = await call(null, "POST", "/v1/sign-in/verify", { email: "late@example.test", code: lateCode });
    check("a code eleven minutes old has run out", late.status === 401);
    mailDown = "brevo 401 unauthorized";
    const down = await call(null, "POST", "/v1/sign-in", { email: "down@example.test" });
    check(
      "a code the mail service refused says so, with the service's status",
      down.status === 502 && down.json.mail === "brevo 401 unauthorized" && /could not send/.test(down.json.error),
      JSON.stringify(down.json),
    );
    mailDown = "fetch failed: api-key=xkeysib-secret";
    const odd = await call(null, "POST", "/v1/sign-in", { email: "down@example.test" });
    check(
      "anything else a failed send says stays inside the host",
      odd.status === 502 && odd.json.mail === "unreachable" && !JSON.stringify(odd.json).includes("secret"),
      JSON.stringify(odd.json),
    );
    mailDown = null;
    let delivered = 0;
    for (let i = 0; i < 5; i++) {
      if ((await call(null, "POST", "/v1/sign-in", { email: "down@example.test" })).status === 200) delivered++;
    }
    check("codes that never left do not count against the hour", delivered === 5);
    const noKey = await call(asha, "POST", "/v1/invites", { kind: "pair", name: "Asha" });
    check("no invitation before the phone has sent its key", noKey.status === 409);
    await call(asha, "PUT", "/v1/key", { public: asha.public });
    const nobody = await call(null, "GET", "/v1/party");
    check("nothing without signing in", nobody.status === 401);
  }

  const bilal = phone("Bilal", content);
  const gita = phone("Gita", content);
  const chen = phone("Chen", content);
  const dev = phone("Dev", content);
  await signIn(bilal, "bilal@example.test");
  await signIn(gita, "gita@example.test");
  await signIn(chen, "chen@example.test");
  await signIn(dev, "dev@example.test");

  console.log("\ntwo people, one code");
  let pairCode;
  {
    const minted = await call(asha, "POST", "/v1/invites", { kind: "pair", name: "Asha" });
    pairCode = minted.json;
    check("a code for one person", minted.status === 200 && /^[0-9A-Z]{4}-[0-9A-Z]{4}$/.test(pairCode.shown));
    check("the QR's link opens the host's page for it", pairCode.link === `${ORIGIN}/j/${pairCode.code}`);
    const page = await host.fetch(new Request(`${ORIGIN}/j/${pairCode.code}`));
    const html = await page.text();
    check("the page shows the code and opens Saekhi", page.status === 200 && html.includes(pairCode.shown) && html.includes("scheme=elevenx"));
    const typo = pairCode.code.slice(0, 3) + (pairCode.code[3] === "7" ? "8" : "7") + pairCode.code.slice(4);
    const wrong = await call(bilal, "GET", `/v1/invites/${typo}`);
    check("a mistyped code is caught as a typo", wrong.status === 400 && /typo/.test(wrong.json.error));
    const own = await call(asha, "GET", `/v1/invites/${pairCode.code}`);
    check("nobody joins their own code", own.status === 409);
    const seen = await call(bilal, "GET", `/v1/invites/${pairCode.shown.toLowerCase()}`);
    check("Bilal sees who is asking before he says yes", seen.status === 200 && seen.json.name === "Asha" && seen.json.kind === "pair");
    const joined = await call(bilal, "POST", `/v1/invites/${pairCode.code}/accept`, { name: "Bilal" });
    const her = joined.json.people.find((p) => p.id === asha.id);
    check("and then they study together, each way", her && her.name === "Asha" && her.sharesWithMe && her.iShareWith && her.public === asha.public);
    const twice = await call(gita, "POST", `/v1/invites/${pairCode.code}/accept`, { name: "Gita" });
    check("a code for one person works once", twice.status === 404);
  }

  console.log("\na guardian");
  {
    const minted = await call(asha, "POST", "/v1/invites", { kind: "guardian", name: "Asha" });
    await call(gita, "POST", `/v1/invites/${minted.json.code}/accept`, { name: "Gita (mum)" });
    const mine = (await call(asha, "GET", "/v1/party")).json.people.find((p) => p.id === gita.id);
    check("Asha shares with her guardian", mine && mine.iShareWith && !mine.sharesWithMe);
    const hers = (await call(gita, "GET", "/v1/party")).json.people.find((p) => p.id === asha.id);
    check("and the guardian sees Asha, sharing nothing back", hers && hers.sharesWithMe && !hers.iShareWith);
  }

  console.log("\nboxes");
  const NOW = clock;
  let shared;
  {
    asha.brain.append(core.examChosenOp("op-1", NOW - 86_400_000, "gmat"));
    for (const [n, card] of ["gq-int-01", "gq-int-02"].entries()) {
      for (const op of JSON.parse(asha.brain.reviewOps(`op-r${n}`, NOW - 3_600_000 + n, card, 3, 4000))) {
        asha.brain.append(JSON.stringify(op));
      }
    }
    asha.brain.append(core.sharingAllowedOp("op-share", NOW - 1000, "warmth"));
    shared = asha.brain.shared(NOW);
    const party = (await call(asha, "GET", "/v1/party")).json.people;
    const boxes = party
      .filter((p) => p.iShareWith)
      .map((p) => ({ partner: p.id, sealed: JSON.parse(core.partySeal(asha.secret, p.public, hex(24), shared)).sealed }));
    boxes.push({ partner: chen.id, sealed: JSON.parse(core.partySeal(asha.secret, chen.public, hex(24), shared)).sealed });
    const put = await call(asha, "PUT", "/v1/boxes", { day: "2026-09-26", boxes });
    check("a box for everybody she shares with is kept, and one for a stranger is not", put.json.kept === 2);

    const got = (await call(bilal, "GET", "/v1/boxes")).json.boxes;
    check("Bilal collects one box, from Asha", got.length === 1 && got[0].from === asha.id && got[0].day === "2026-09-26");
    const opened = core.partyOpen(bilal.secret, asha.public, got[0].sealed);
    check("and opens exactly what she shared", opened === shared);
    let thief = null;
    try {
      thief = core.partyOpen(chen.secret, asha.public, got[0].sealed);
    } catch {
      thief = null;
    }
    check("nobody else can open it", thief === null);
    const gitaGot = (await call(gita, "GET", "/v1/boxes")).json.boxes;
    check("her guardian collects hers too", gitaGot.length === 1 && core.partyOpen(gita.secret, asha.public, gitaGot[0].sealed) === shared);
    const landscape = JSON.parse(gita.brain.partnerScene(opened, NOW, 330));
    check(
      "and sees her forest - a tree for each thing she met - with no lanterns and no clouds",
      landscape.trees.length === JSON.parse(opened).concepts.length && landscape.trees.length > 0 && landscape.lanterns === 0 && landscape.clouds === 0,
    );
    const back = await call(gita, "PUT", "/v1/boxes", {
      day: "2026-09-26",
      boxes: [{ partner: asha.id, sealed: JSON.parse(core.partySeal(gita.secret, asha.public, hex(24), "{}")).sealed }],
    });
    check("a guardian cannot push a box onto the one they look after", back.json.kept === 0);
    const seen = (await call(bilal, "GET", "/v1/party")).json.people.find((p) => p.id === asha.id);
    check("Bilal sees the day Asha was here, and nothing finer", seen.seen === "2026-09-26");
    const readable = db.raw.prepare("select sealed from box").all().map((r) => r.sealed).join(" ");
    check("the host's database holds nothing it can read", !readable.includes("quant") && !readable.includes("warmth"));
    const noDay = await call(asha, "PUT", "/v1/boxes", { day: "Saturday", boxes: [] });
    check("a box's day is a date and nothing else", noDay.status === 400);
  }

  console.log("\na group");
  {
    const minted = await call(chen, "POST", "/v1/invites", { kind: "group", name: "Chen", circleName: "GMAT October" });
    check("a code for a group", minted.status === 200 && minted.json.circle.name === "GMAT October");
    await call(dev, "POST", `/v1/invites/${minted.json.code}/accept`, { name: "dev" });
    const preview = await call(asha, "GET", `/v1/invites/${minted.json.code}`);
    check("who is already in it, alphabetically", JSON.stringify(preview.json.members) === JSON.stringify(["Chen", "dev"]));
    const joined = await call(asha, "POST", `/v1/invites/${minted.json.code}/accept`, { name: "Asha" });
    const names = joined.json.people.map((p) => p.name);
    check(
      "everyone in it, with everyone who joins",
      ["Chen", "dev"].every((n) => names.includes(n)) && joined.json.people.filter((p) => ["Chen", "dev"].includes(p.name)).every((p) => p.sharesWithMe && p.iShareWith),
    );
    check("and her party is alphabetical, whatever the case", JSON.stringify(names) === JSON.stringify(["Bilal", "Chen", "dev", "Gita (mum)"]));
    const devParty = (await call(dev, "GET", "/v1/party")).json;
    check("Dev sees Asha arrive", devParty.people.some((p) => p.id === asha.id) && devParty.circles.some((c) => c.name === "GMAT October"));
    const circleId = minted.json.circle.id;
    await call(dev, "DELETE", `/v1/circles/${circleId}/me`);
    const after = (await call(dev, "GET", "/v1/party")).json;
    check("leaving the group leaves everyone it brought", after.people.length === 0 && after.circles.length === 0);
    const chenAfter = (await call(chen, "GET", "/v1/party")).json.people.map((p) => p.name);
    check("and they no longer have him", !chenAfter.includes("dev") && chenAfter.includes("Asha"));
  }

  console.log("\nletting go");
  {
    await call(bilal, "DELETE", `/v1/people/${asha.id}`);
    const hers = (await call(asha, "GET", "/v1/party")).json.people.map((p) => p.id);
    check("removing somebody removes both ways", !hers.includes(bilal.id));
    const boxes = (await call(bilal, "GET", "/v1/boxes")).json.boxes;
    check("and what she shared with him is gone", boxes.length === 0);
    await call(asha, "DELETE", "/v1/boxes");
    const gitaNow = (await call(gita, "GET", "/v1/boxes")).json.boxes;
    check("turning sharing off takes every box back", gitaNow.length === 0);
    await call(asha, "DELETE", "/v1/me");
    const left = ["reader", "session", "link", "box", "invite", "member"]
      .map((t) => db.raw.prepare(`select count(*) as n from ${t} where ${t === "reader" ? "id" : t === "session" || t === "member" ? "reader" : t === "invite" ? "owner" : "owner"} = ?`).get(asha.id).n)
      .reduce((a, b) => a + b, 0);
    const asPartner = db.raw.prepare("select count(*) as n from link where partner = ?").get(asha.id).n;
    check("deleting the account leaves nothing of her", left === 0 && asPartner === 0);
    const gone = await call(asha, "GET", "/v1/party");
    check("and her phone is signed out", gone.status === 401);
  }

  console.log("\nwhat never travels");
  {
    const leaked = answers.filter((a) => /@example\.test/.test(a));
    check("no answer ever carried anybody's email", leaked.length === 0, leaked[0]);
    const counted = answers.filter((a) => /"(count|total|rank|streak|score)"/.test(a));
    check("no answer carries a count, a total, a rank or a streak", counted.length === 0, counted[0]);
  }

  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
