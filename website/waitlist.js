// The waitlist (the owner, 1 Nov 2026: "we need an waitlist count so when we
// are on playstore and app store we can mail our waitlist"). One small table
// in Cloudflare D1, behind three routes on saekhi.com:
//
//   GET  /api/waitlist          how many are on it            -> { ok, count }
//   POST /api/waitlist          join it (JSON, or a plain form post)
//                               -> { ok, position, count, already }
//   GET  /api/waitlist/export   everyone, as CSV, for the launch email - only
//                               with `Authorization: Bearer <WAITLIST_ADMIN_TOKEN>`
//
// What is kept is only what the launch email needs: the address, which store
// to tell them about, whether they also asked for the Android beta now, and
// when they joined. No name, no IP address, no country, no tracking. The
// privacy page says so (privacy.html, "The waitlist").
//
// Until the D1 binding exists (wrangler.jsonc, `WAITLIST`), every route
// answers 503 "not-ready" and the page offers to send the same thing by email
// instead, so the form never loses what someone typed.

const TABLE = `CREATE TABLE IF NOT EXISTS waitlist (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  email TEXT NOT NULL UNIQUE,
  platform TEXT NOT NULL CHECK (platform IN ('android', 'iphone')),
  beta INTEGER NOT NULL DEFAULT 0,
  joined_at TEXT NOT NULL
)`;

/** The address a browser's own `type=email` accepts (the HTML standard), lowercased. */
const EMAIL =
  /^[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/;
const PLATFORMS = ["android", "iphone"];
const MAX_BODY = 2048;

// The table is made the first time this copy of the script needs it, so there
// is no migration to remember: a new database works on its first request.
let made = null;
function ready(db) {
  made ??= db
    .prepare(TABLE)
    .run()
    .catch((e) => {
      made = null;
      throw e;
    });
  return made;
}

/** For tests: forget that the table was made, as a fresh copy of the script would. */
export function _reset() {
  made = null;
}

const json = (body, status = 200, headers = {}) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store", ...headers },
  });

export async function waitlist(request, env, url) {
  const db = env.WAITLIST;
  if (url.pathname === "/api/waitlist/export") return exportList(request, env, db);
  if (url.pathname !== "/api/waitlist") return json({ ok: false, error: "not-found" }, 404);
  if (request.method !== "GET" && request.method !== "POST")
    return json({ ok: false, error: "method" }, 405, { allow: "GET, POST" });
  if (!db) return json({ ok: false, error: "not-ready" }, 503);
  await ready(db);

  if (request.method === "GET") {
    const { n } = await db.prepare("SELECT COUNT(*) AS n FROM waitlist").first();
    return json({ ok: true, count: n }, 200, { "cache-control": "public, max-age=30" });
  }
  return join(request, db, url);
}

async function join(request, db, url) {
  // Only this site's own pages may add to the list. A browser always says
  // where a cross-site post came from; a plain script that leaves it out still
  // has to get past everything below.
  const origin = request.headers.get("origin");
  if (origin && origin !== url.origin) return json({ ok: false, error: "origin" }, 403);

  const type = request.headers.get("content-type") ?? "";
  const form = type.includes("application/x-www-form-urlencoded") || type.includes("multipart/form-data");
  const text = await request.text();
  if (text.length > MAX_BODY) return json({ ok: false, error: "too-big" }, 413);

  let input;
  try {
    input = form ? Object.fromEntries(new URLSearchParams(text)) : JSON.parse(text);
  } catch {
    return json({ ok: false, error: "bad-request" }, 400);
  }
  if (!input || typeof input !== "object") return json({ ok: false, error: "bad-request" }, 400);

  // A form posted without scripts comes back to the page, which says how it went.
  const done = (body, status) =>
    form ? Response.redirect(`${url.origin}/?waitlist=${body.ok ? body.position : body.error}#join`, 303) : json(body, status);

  // The field no person sees. Anything that fills it in is told it worked and
  // is kept nowhere.
  if (typeof input.website === "string" && input.website.trim() !== "") return done({ ok: true, position: 0 }, 200);

  const email = typeof input.email === "string" ? input.email.trim().toLowerCase() : "";
  if (email.length > 254 || !EMAIL.test(email)) return done({ ok: false, error: "email" }, 400);
  const platform = typeof input.platform === "string" ? input.platform.toLowerCase() : "";
  if (!PLATFORMS.includes(platform)) return done({ ok: false, error: "platform" }, 400);
  const beta = platform === "android" && (input.beta === true || input.beta === "on" || input.beta === "1") ? 1 : 0;

  let already = false;
  let row = await db.prepare("SELECT id FROM waitlist WHERE email = ?").bind(email).first();
  if (row) {
    already = true;
    // Someone who joins again may have changed phones, or now wants the beta.
    await db.prepare("UPDATE waitlist SET platform = ?, beta = MAX(beta, ?) WHERE id = ?").bind(platform, beta, row.id).run();
  } else {
    try {
      row = await db
        .prepare("INSERT INTO waitlist (email, platform, beta, joined_at) VALUES (?, ?, ?, ?) RETURNING id")
        .bind(email, platform, beta, new Date().toISOString())
        .first();
    } catch {
      // Two joins with one address at the same moment: the other one won.
      row = await db.prepare("SELECT id FROM waitlist WHERE email = ?").bind(email).first();
      already = true;
      if (!row) return done({ ok: false, error: "failed" }, 500);
    }
  }
  const { n: position } = await db.prepare("SELECT COUNT(*) AS n FROM waitlist WHERE id <= ?").bind(row.id).first();
  const { n: count } = await db.prepare("SELECT COUNT(*) AS n FROM waitlist").first();
  return done({ ok: true, position, count, already }, 200);
}

/** Two strings compared in the same time whatever they hold. */
function same(a, b) {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

/** A spreadsheet treats a cell starting with = + - or @ as a formula; this one never does. */
function cell(v) {
  let s = String(v);
  if (/^[=+\-@]/.test(s)) s = "'" + s;
  return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

async function exportList(request, env, db) {
  const token = env.WAITLIST_ADMIN_TOKEN;
  // With no token set, the export does not exist at all.
  if (!token) return json({ ok: false, error: "not-found" }, 404);
  if (request.method !== "GET") return json({ ok: false, error: "method" }, 405, { allow: "GET" });
  const given = (request.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!same(given, token)) return json({ ok: false, error: "unauthorized" }, 401, { "www-authenticate": "Bearer" });
  if (!db) return json({ ok: false, error: "not-ready" }, 503);
  await ready(db);
  const { results } = await db.prepare("SELECT email, platform, beta, joined_at FROM waitlist ORDER BY id").all();
  const lines = ["email,platform,android_beta,joined_at", ...results.map((r) => [r.email, r.platform, r.beta ? "yes" : "no", r.joined_at].map(cell).join(","))];
  return new Response(lines.join("\r\n") + "\r\n", {
    headers: {
      "content-type": "text/csv; charset=utf-8",
      "content-disposition": 'attachment; filename="saekhi-waitlist.csv"',
      "cache-control": "no-store",
    },
  });
}
