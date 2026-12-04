// Which host serves what: the investor note only on investors.saekhi.com,
// the introduction on saekhi.com. Run with `npm run test:worker`.
import worker from "../worker.js";
const env = { ASSETS: { fetch: async (r) => new Response("asset:" + new URL(r.url).pathname) } };
const cases = [
  ["https://saekhi.com/", "asset:/"],
  ["https://saekhi.com/guide.html", "asset:/guide.html"],
  ["https://saekhi.com/assets/og.png", "asset:/assets/og.png"],
  ["https://saekhi.com/investors/", "301 https://investors.saekhi.com/"],
  ["https://saekhi.com/investors", "301 https://investors.saekhi.com/"],
  ["https://www.saekhi.com/investors/index.html", "301 https://investors.saekhi.com/"],
  ["https://www.saekhi.com/", "301 https://saekhi.com/"],
  ["https://www.saekhi.com/guide.html?x=1", "301 https://saekhi.com/guide.html?x=1"],
  ["https://saekhi.example.workers.dev/investors/", "asset:/investors/"],
  ["https://investors.saekhi.com/", "asset:/investors/"],
  ["https://investors.saekhi.com/index.html", "asset:/investors/"],
  ["https://investors.saekhi.com/assets/home-abc.js", "asset:/assets/home-abc.js"],
  ["https://investors.saekhi.com/favicon.png", "asset:/favicon.png"],
  ["https://investors.saekhi.com/guide.html", "301 https://saekhi.com/guide.html"],
  ["https://investors.saekhi.com/privacy.html?x=1", "301 https://saekhi.com/privacy.html?x=1"],
];
let ok = 0;
let total = cases.length;

// Whose day the home page follows (story.js), from the network a visit comes
// from. Students first (dec-site-no-chooser, 4 Dec 2026): only a company's own
// network turns it to a working day; the city never decides it.
const { storyFor } = await import("../story.js");
const stories = [
  [{ asOrganization: "Indian Institute of Technology Bombay", city: "Mumbai" }, "student"],
  [{ asOrganization: "ERNET India", city: "Delhi" }, "student"],
  [{ asOrganization: "University of Delhi" }, "student"],
  [{ asOrganization: "Indian Institute of Science", city: "Bengaluru" }, "student"],
  [{ asOrganization: "Infosys Limited", city: "Mysuru" }, "work"],
  [{ asOrganization: "Tata Consultancy Services Limited", city: "Pune" }, "work"],
  [{ asOrganization: "Reliance Jio Infocomm Limited", city: "Bengaluru" }, "student"],
  [{ asOrganization: "Bharti Airtel Ltd.", city: "Jaipur" }, "student"],
  [{ asOrganization: "Google LLC", city: "Lucknow" }, "student"],
  [{ asOrganization: "Atria Convergence Technologies", city: "Hyderabad" }, "student"],
  [{ city: "Gurugram" }, "student"],
  [{}, "student"],
];
for (const [cf, want] of stories) {
  const got = storyFor(cf).who, pass = got === want;
  total++; ok += pass;
  console.log(pass ? "pass" : "FAIL", "story", JSON.stringify(cf), "->", got);
}
{
  const r = await worker.fetch(new Request("https://saekhi.com/api/story"), env), j = await r.json();
  const pass = j.who === "student" && r.headers.get("cache-control") === "private, no-store";
  total++; ok += pass; console.log(pass ? "pass" : "FAIL", "/api/story ->", JSON.stringify(j), r.headers.get("cache-control"));
}
for (const [u, want] of cases) {
  const r = await worker.fetch(new Request(u), env);
  const got = r.status === 301 ? `301 ${r.headers.get("location")}` : await r.text();
  const pass = got === want;
  ok += pass;
  console.log(pass ? "pass" : "FAIL", u, "->", got);
}

// The waitlist (waitlist.js), against node:sqlite standing in for D1 - the
// same SQL, run by the engine D1 is built on (as party/test/host.cjs does).
const { DatabaseSync } = await import("node:sqlite");
function d1() {
  const db = new DatabaseSync(":memory:");
  const statement = (sql, args = []) => ({
    bind: (...more) => statement(sql, more),
    first: async () => db.prepare(sql).get(...args) ?? null,
    all: async () => ({ results: db.prepare(sql).all(...args) }),
    run: async () => (db.prepare(sql).run(...args), { success: true }),
    _exec: () => db.prepare(sql).run(...args),
  });
  // D1's batch: every statement or none, in one transaction
  const batch = async (list) => {
    db.exec("BEGIN");
    try {
      list.forEach((st) => st._exec());
      db.exec("COMMIT");
    } catch (e) {
      db.exec("ROLLBACK");
      throw e;
    }
    return list.map(() => ({ success: true }));
  };
  return { raw: db, prepare: (sql) => statement(sql), batch };
}
const SITE = "https://saekhi.com";
const post = (body, { origin = SITE, type = "application/json" } = {}) =>
  new Request(`${SITE}/api/waitlist`, {
    method: "POST",
    headers: { "content-type": type, ...(origin ? { origin } : {}) },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
const db = d1();
const live = { ...env, WAITLIST: db };
const read = async (r) => `${r.status} ${r.status === 303 ? r.headers.get("location") : await r.text()}`;
const checks = [
  ["no database yet: the count says so", () => worker.fetch(new Request(`${SITE}/api/waitlist`), env), '503 {"ok":false,"error":"not-ready"}'],
  ["no database yet: a join says so", () => worker.fetch(post({ email: "a@b.co", platform: "android" }), env), '503 {"ok":false,"error":"not-ready"}'],
  ["an empty list counts 0", () => worker.fetch(new Request(`${SITE}/api/waitlist`), live), '200 {"ok":true,"count":0}'],
  ["the first to join is #1, with only an email", () => worker.fetch(post({ email: " Asha@Example.com " }), live), '200 {"ok":true,"position":1,"count":1,"already":false}'],
  ["joining again keeps your place", () => worker.fetch(post({ email: "asha@example.com" }), live), '200 {"ok":true,"position":1,"count":1,"already":true}'],
  ["a page cached from before may still say which phone", () => worker.fetch(post({ email: "ravi@example.in", platform: "iphone" }), live), '200 {"ok":true,"position":2,"count":2,"already":false}'],
  ["not an address", () => worker.fetch(post({ email: "ravi@" }), live), '400 {"ok":false,"error":"email"}'],
  ["no such phone", () => worker.fetch(post({ email: "x@example.com", platform: "nokia" }), live), '400 {"ok":false,"error":"platform"}'],
  ["the hidden field is told yes and kept nowhere", () => worker.fetch(post({ email: "bot@example.com", platform: "android", website: "http://spam" }), live), '200 {"ok":true,"position":0}'],
  ["another site may not add to it", () => worker.fetch(post({ email: "x@example.com", platform: "android" }, { origin: "https://evil.example" }), live), '403 {"ok":false,"error":"origin"}'],
  ["too much is refused", () => worker.fetch(post({ email: "x@example.com", platform: "android", pad: "x".repeat(3000) }), live), '413 {"ok":false,"error":"too-big"}'],
  ["not JSON", () => worker.fetch(post("{nope"), live), '400 {"ok":false,"error":"bad-request"}'],
  ["a form without scripts comes back to the page", () => worker.fetch(post("email=meera%40example.org", { type: "application/x-www-form-urlencoded" }), live), `303 ${SITE}/?waitlist=3#join`],
  ["a bad form comes back with why", () => worker.fetch(post("email=nope", { type: "application/x-www-form-urlencoded" }), live), `303 ${SITE}/?waitlist=email#join`],
  ["only GET and POST", () => worker.fetch(new Request(`${SITE}/api/waitlist`, { method: "DELETE" }), live), '405 {"ok":false,"error":"method"}'],
  ["an address a spreadsheet would run joins", () => worker.fetch(post({ email: "=1+1@example.com" }), live), '200 {"ok":true,"position":4,"count":4,"already":false}'],
  ["the count", () => worker.fetch(new Request(`${SITE}/api/waitlist`), live), '200 {"ok":true,"count":4}'],
  ["www moves to saekhi.com", () => worker.fetch(new Request("https://www.saekhi.com/api/waitlist"), live), "301 "],
  ["the investor note reads the count on its own host", () => worker.fetch(new Request("https://investors.saekhi.com/api/waitlist"), live), '200 {"ok":true,"count":4}'],
  [
    "the investors host cannot join",
    () => worker.fetch(new Request("https://investors.saekhi.com/api/waitlist", { method: "POST", headers: { "content-type": "application/json", origin: "https://investors.saekhi.com" }, body: JSON.stringify({ email: "inv@example.com" }) }), live),
    "301 ", // the export check below still finds four rows, so nothing joined
  ],
  ["nor export", () => worker.fetch(new Request("https://investors.saekhi.com/api/waitlist/export", { headers: { authorization: "Bearer s3cret-token" } }), { ...live, WAITLIST_ADMIN_TOKEN: "s3cret-token" }), "301 "],
  ["no token set: no export", () => worker.fetch(new Request(`${SITE}/api/waitlist/export`), live), '404 {"ok":false,"error":"not-found"}'],
  ["the wrong token", () => worker.fetch(new Request(`${SITE}/api/waitlist/export`, { headers: { authorization: "Bearer nope" } }), { ...live, WAITLIST_ADMIN_TOKEN: "s3cret-token" }), '401 {"ok":false,"error":"unauthorized"}'],
  [
    "the right token: everyone, as CSV, formulas defused",
    () => worker.fetch(new Request(`${SITE}/api/waitlist/export`, { headers: { authorization: "Bearer s3cret-token" } }), { ...live, WAITLIST_ADMIN_TOKEN: "s3cret-token" }),
    (got) => {
      const rows = got.replace(/\d{4}-\d\d-\d\dT[\d:.]+Z/g, "T").split("\r\n");
      return rows[0] === "200 email,platform,android_beta,joined_at" && rows[1] === "asha@example.com,,no,T" && rows[2] === "ravi@example.in,iphone,no,T" && rows[3] === "meera@example.org,,no,T" && rows[4] === "'=1+1@example.com,,no,T" && rows.length === 6;
    },
  ],
];
for (const [name, run, want] of checks) {
  total++;
  let got;
  try {
    got = await read(await run());
  } catch (e) {
    got = "threw " + e.message;
  }
  const pass = typeof want === "function" ? want(got) : want.endsWith(" ") ? got.startsWith(want) : got === want;
  ok += pass;
  console.log(pass ? "pass" : "FAIL", "waitlist:", name, "->", got.length > 160 ? got.slice(0, 160) + "…" : got);
}
const left = db.raw.prepare("select count(*) as n from waitlist where email like 'bot@%'").get().n;
total++;
ok += left === 0;
console.log(left === 0 ? "pass" : "FAIL", "waitlist: the hidden-field join left no row");

// A list made before 2 Dec 2026, when the phone was required: the first request
// rebuilds the table once, keeping every row and its place, and an email alone joins.
{
  const { _reset } = await import("../waitlist.js");
  _reset();
  const old = d1();
  old.raw.exec(`CREATE TABLE waitlist (id INTEGER PRIMARY KEY AUTOINCREMENT, email TEXT NOT NULL UNIQUE,
    platform TEXT NOT NULL CHECK (platform IN ('android', 'iphone')), beta INTEGER NOT NULL DEFAULT 0, joined_at TEXT NOT NULL)`);
  old.raw.exec(`INSERT INTO waitlist (email, platform, beta, joined_at) VALUES ('first@example.com', 'android', 1, '2026-11-02T10:00:00Z'), ('second@example.com', 'iphone', 0, '2026-11-03T10:00:00Z')`);
  const r = await read(await worker.fetch(post({ email: "third@example.com" }), { ...env, WAITLIST: old }));
  const rows = old.raw.prepare("SELECT id, email, platform, beta FROM waitlist ORDER BY id").all().map((x) => `${x.id}:${x.email}:${x.platform}:${x.beta}`).join(" ");
  const sql = old.raw.prepare("SELECT sql FROM sqlite_master WHERE name = 'waitlist'").get().sql;
  const pass = r === '200 {"ok":true,"position":3,"count":3,"already":false}' && rows === "1:first@example.com:android:1 2:second@example.com:iphone:0 3:third@example.com:null:0" && !/platform TEXT NOT NULL/.test(sql);
  total++;
  ok += pass;
  console.log(pass ? "pass" : "FAIL", "waitlist: a list from before 2 Dec keeps everyone, and an email alone joins ->", r, rows);
}

console.log(`${ok}/${total}`);
process.exit(ok === total ? 0 : 1);
