// The party host (ADR-0096): how the people a reader studies with find each
// other, and how what each lets the others see gets from one phone to another.
//
// ## What it is, in one paragraph
//
// A reader signs in with their email (a six-digit code, mailed). Their phone
// makes a key pair and tells this host the public half. To study with
// somebody, one phone asks for a code - for one person, for a guardian, or for
// a group - shows it as a QR or reads it aloud, and the other phone enters it.
// From then on each phone, whenever Saekhi opens, seals what its reader shares
// (`brain_wire::shared`, ADR-0077) once for each partner who may see it and
// drops the boxes here; each partner's phone collects the boxes sealed for it
// and opens them. The day each box was sealed is the only other thing that
// travels: *here today*, *last here Tuesday*, and nothing finer.
//
// ## What this host never holds
//
// - **What anybody studies.** Boxes are sealed on the sender's phone for one
//   recipient (`crates/link/src/party.rs`); this host cannot open one.
// - **A partner's email.** A reader's email is how the host knows them on a
//   new phone. It is never shown to anybody, and nobody can be found by it.
// - **A directory.** There is no search, no suggestion and no list of
//   readers. People meet by a code one of them chose to show (the owner, 19
//   Sep 2026: *"nothing beyond QR and codes"*).
// - **Anything countable about a person.** No totals, no ranks, no streaks,
//   no time of day. A box's day is a date, as the sender's phone saw it.
//
// Plain JavaScript with no dependencies. The core arrives as an argument (the
// WASM build in the Worker, the Node build in the tests), as do the database
// (D1 in the Worker, SQLite in the tests), the mailer, the clock and the
// random source, so every rule here is tested with nothing faked but the
// transport.

/** How long a sign-in code lives. */
const CODE_LIFE_MS = 10 * 60 * 1000;

/** Wrong guesses allowed on one sign-in code. */
const CODE_TRIES = 5;

/** Codes mailed to one address in one hour. */
const CODES_PER_HOUR = 5;

/** How long an invitation to one person or a guardian lives. */
const INVITE_LIFE_MS = 24 * 60 * 60 * 1000;

/** How long an invitation to a group lives: a group fills over days. */
const GROUP_INVITE_LIFE_MS = 7 * 24 * 60 * 60 * 1000;

/** The most boxes one publish may carry: people, not a crowd. */
const MAX_BOXES = 200;

/** The largest sealed box accepted. A shape of every concept in every bundle
 * is well under this. */
const MAX_BOX = 128 * 1024;

/** The longest name anybody may offer. */
const MAX_NAME = 40;

/** What an invitation can be. */
const KINDS = new Set(["pair", "guardian", "group"]);

const HEX_64 = /^[0-9a-f]{64}$/;
const DAY = /^\d{4}-\d{2}-\d{2}$/;
const EMAIL = /^[^\s@]{1,64}@[^\s@]{1,255}\.[^\s@]{2,}$/;

/**
 * The host.
 *
 * @param {object} deps
 * @param {{partyCodeMint: Function, partyCode: Function}} deps.brain
 * @param {object} deps.db       D1, or anything with its prepare/bind/first/all/run
 * @param {{send: Function}} deps.mail
 * @param {string} deps.origin   Where this host is served, for the links in a QR
 * @param {() => number} [deps.now]
 * @param {(n: number) => Uint8Array} [deps.random]
 */
export function partyHost({
  brain,
  db,
  mail,
  origin,
  now = () => Date.now(),
  random = (n) => crypto.getRandomValues(new Uint8Array(n)),
}) {
  const hex = (bytes) => Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
  const q = (sql, ...args) => db.prepare(sql).bind(...args);

  async function sha256(text) {
    const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
    return hex(new Uint8Array(digest));
  }

  /** The reader a request is from, or null. */
  async function who(request) {
    const token = bearer(request);
    if (!token) return null;
    const row = await q(
      "select reader.id, reader.email, reader.public from session join reader on reader.id = session.reader where session.token_hash = ?",
      await sha256(token),
    ).first();
    return row ?? null;
  }

  // ---- signing in ----------------------------------------------------------

  async function signIn(body) {
    const email = String(body?.email ?? "").trim().toLowerCase();
    if (!EMAIL.test(email)) return json(400, { error: "That does not look like an email address." });
    const hour = Math.floor(now() / 3_600_000);
    const row = await q("select sent_hour, sent_count from sign_in where email = ?", email).first();
    const sent = row && row.sent_hour === hour ? row.sent_count : 0;
    if (sent >= CODES_PER_HOUR) {
      return json(429, { error: "Too many codes for this address. Try again in an hour." });
    }
    // Six digits from a 32-bit draw: the bias of the modulus is under one
    // part in four thousand, which a five-guess limit makes irrelevant.
    const draw = new DataView(random(4).buffer).getUint32(0);
    const code = String(draw % 1_000_000).padStart(6, "0");
    await q(
      "insert into sign_in (email, code_hash, expires, tries, sent_hour, sent_count) values (?, ?, ?, 0, ?, ?) " +
        "on conflict (email) do update set code_hash = excluded.code_hash, expires = excluded.expires, tries = 0, " +
        "sent_hour = excluded.sent_hour, sent_count = excluded.sent_count",
      email,
      await sha256(`${email}:${code}`),
      now() + CODE_LIFE_MS,
      hour,
      sent + 1,
    ).run();
    try {
      await mail.send({
        to: email,
        subject: `${code} is your Saekhi code`,
        text:
          `Your Saekhi sign-in code is ${code}.\n\n` +
          "It works for ten minutes. If you did not ask for it, ignore this email: " +
          "nobody can sign in without the code.\n\n" +
          "Saekhi never shows your email to the people you study with.",
      });
    } catch (e) {
      // A code that never left must not stand, and must not count against the
      // hour. `mail` is the service's own status ("brevo 401 unauthorized"),
      // never its key: the one clue the owner has, since logs are off.
      await q("update sign_in set expires = 0, sent_count = ? where email = ?", sent, email).run();
      return json(502, { error: "Saekhi could not send the code just now. Try again in a few minutes.", mail: mailFault(e) });
    }
    return json(200, { sent: true });
  }

  async function verify(body) {
    const email = String(body?.email ?? "").trim().toLowerCase();
    const code = String(body?.code ?? "").replace(/\s/g, "");
    const row = await q("select code_hash, expires, tries from sign_in where email = ?", email).first();
    if (!row || row.expires < now() || row.tries >= CODE_TRIES) {
      return json(401, { error: "That code has run out. Ask for a new one." });
    }
    if ((await sha256(`${email}:${code}`)) !== row.code_hash) {
      await q("update sign_in set tries = tries + 1 where email = ?", email).run();
      const left = CODE_TRIES - row.tries - 1;
      return json(401, {
        error: left > 0 ? "That is not the code. Check the email and try again." : "That code has run out. Ask for a new one.",
      });
    }
    await q("delete from sign_in where email = ?", email).run();

    let reader = await q("select id from reader where email = ?", email).first();
    if (!reader) {
      reader = { id: hex(random(16)) };
      await q("insert into reader (id, email, created) values (?, ?, ?)", reader.id, email, now()).run();
    }
    const token = hex(random(32));
    await q("insert into session (token_hash, reader, created) values (?, ?, ?)", await sha256(token), reader.id, now()).run();
    return json(200, { token, reader: reader.id });
  }

  // ---- the key -------------------------------------------------------------

  async function setKey(me, body) {
    const key = String(body?.public ?? "");
    if (!HEX_64.test(key)) return json(400, { error: "A public key is 64 hex characters." });
    await q("update reader set public = ? where id = ?", key, me.id).run();
    return json(200, { ok: true });
  }

  // ---- invitations ---------------------------------------------------------

  async function mint(me, body) {
    const kind = String(body?.kind ?? "");
    if (!KINDS.has(kind)) return json(400, { error: "An invitation is for one person, a guardian, or a group." });
    const name = cleanName(body?.name);
    if (!name) return json(400, { error: "Say what you would like to be called." });
    if (!me.public) return json(409, { error: "This phone has not sent its key yet." });

    let circle = null;
    if (kind === "group") {
      if (body?.circle) {
        const mine = await q("select circle.id, circle.name from circle join member on member.circle = circle.id where circle.id = ? and member.reader = ?", String(body.circle), me.id).first();
        if (!mine) return json(404, { error: "You are not in that group." });
        circle = mine;
      } else {
        const circleName = cleanName(body?.circleName);
        if (!circleName) return json(400, { error: "Give the group a name." });
        circle = { id: hex(random(12)), name: circleName };
        await q("insert into circle (id, name, created) values (?, ?, ?)", circle.id, circle.name, now()).run();
        await q("insert into member (circle, reader, name) values (?, ?, ?)", circle.id, me.id, name).run();
      }
    }

    // A fresh code; on the one-in-a-trillion clash, another.
    let code;
    for (let tries = 0; tries < 4; tries++) {
      code = JSON.parse(brain.partyCodeMint(hex(random(5))));
      const taken = await q("select 1 as x from invite where code = ?", code.code).first();
      if (!taken) break;
    }
    const expires = now() + (kind === "group" ? GROUP_INVITE_LIFE_MS : INVITE_LIFE_MS);
    await q(
      "insert into invite (code, owner, kind, circle, name, expires) values (?, ?, ?, ?, ?, ?)",
      code.code,
      me.id,
      kind,
      circle?.id ?? null,
      name,
      expires,
    ).run();
    return json(200, {
      code: code.code,
      shown: code.shown,
      link: `${origin}/j/${code.code}`,
      kind,
      circle: circle ? { id: circle.id, name: circle.name } : null,
      expires,
    });
  }

  async function invitation(codeText) {
    let code;
    try {
      code = JSON.parse(brain.partyCode(codeText)).code;
    } catch (e) {
      return { error: json(400, { error: String(e?.message ?? e) }) };
    }
    const row = await q(
      "select invite.code, invite.owner, invite.kind, invite.circle, invite.name, invite.expires, reader.public, circle.name as circle_name " +
        "from invite join reader on reader.id = invite.owner left join circle on circle.id = invite.circle where invite.code = ?",
      code,
    ).first();
    if (!row || row.expires < now()) {
      return { error: json(404, { error: "That code is not open any more. Ask for a new one." }) };
    }
    return { row };
  }

  async function preview(me, codeText) {
    const { row, error } = await invitation(codeText);
    if (error) return error;
    if (row.owner === me.id) return json(409, { error: "That is your own code." });
    const members =
      row.kind === "group"
        ? (await q("select name from member where circle = ? order by lower(name), reader", row.circle).all()).results.map((m) => m.name)
        : [];
    return json(200, {
      kind: row.kind,
      name: row.name,
      circle: row.circle_name ?? null,
      members,
      public: row.public,
    });
  }

  async function accept(me, codeText, body) {
    const { row, error } = await invitation(codeText);
    if (error) return error;
    if (row.owner === me.id) return json(409, { error: "That is your own code." });
    if (!me.public) return json(409, { error: "This phone has not sent its key yet." });
    const name = cleanName(body?.name);
    if (!name) return json(400, { error: "Say what you would like to be called." });

    // Links are made whole or not at all, as one batch.
    const statements = [];
    const link = (owner, partner, ownerName, partnerName, via) =>
      statements.push(
        q(
          "insert into link (owner, partner, owner_name, partner_name, via, since) values (?, ?, ?, ?, ?, ?) " +
            "on conflict (owner, partner) do update set owner_name = excluded.owner_name, partner_name = excluded.partner_name",
          owner,
          partner,
          ownerName,
          partnerName,
          via,
          now(),
        ),
      );

    if (row.kind === "pair") {
      link(row.owner, me.id, row.name, name, "pair");
      link(me.id, row.owner, name, row.name, "pair");
      statements.push(q("delete from invite where code = ?", row.code));
    } else if (row.kind === "guardian") {
      // The one who asked is the one looked after: they share with the
      // guardian, and the guardian shares nothing back unless they choose to.
      link(row.owner, me.id, row.name, name, "guardian");
      statements.push(q("delete from invite where code = ?", row.code));
    } else {
      // A group is multi-way: everyone in it, with everyone who joins.
      const members = (await q("select reader, name from member where circle = ?", row.circle).all()).results;
      for (const m of members) {
        if (m.reader === me.id) continue;
        link(m.reader, me.id, m.name, name, row.circle);
        link(me.id, m.reader, name, m.name, row.circle);
      }
      statements.push(
        q("insert into member (circle, reader, name) values (?, ?, ?) on conflict (circle, reader) do update set name = excluded.name", row.circle, me.id, name),
      );
    }
    await db.batch(statements);
    return party(me);
  }

  async function withdraw(me, codeText) {
    let code;
    try {
      code = JSON.parse(brain.partyCode(codeText)).code;
    } catch {
      return json(400, { error: "That is not a code." });
    }
    await q("delete from invite where code = ? and owner = ?", code, me.id).run();
    return json(200, { ok: true });
  }

  // ---- the party -----------------------------------------------------------

  /** Everybody this reader is linked with, either way, alphabetically. */
  async function party(me) {
    const rows = (
      await q(
        "select other.id, other.public, " +
          "(select owner_name from link where owner = other.id and partner = ?) as their_name, " +
          "(select partner_name from link where owner = ? and partner = other.id) as my_name_for_them, " +
          "exists (select 1 from link where owner = other.id and partner = ?) as shares_with_me, " +
          "exists (select 1 from link where owner = ? and partner = other.id) as i_share_with, " +
          "(select day from box where owner = other.id and partner = ?) as seen " +
          "from reader as other where other.id in " +
          "(select partner from link where owner = ? union select owner from link where partner = ?)",
        ...Array(7).fill(me.id),
      ).all()
    ).results;
    const circles = (
      await q("select circle.id, circle.name from circle join member on member.circle = circle.id where member.reader = ? order by lower(circle.name), circle.id", me.id).all()
    ).results;
    const circleOf = new Map();
    for (const c of circles) {
      const members = (await q("select reader from member where circle = ?", c.id).all()).results;
      for (const m of members) {
        if (!circleOf.has(m.reader)) circleOf.set(m.reader, []);
        circleOf.get(m.reader).push(c.name);
      }
    }
    const people = rows
      .map((r) => ({
        id: r.id,
        name: r.their_name ?? r.my_name_for_them ?? "",
        public: r.public,
        sharesWithMe: Boolean(r.shares_with_me),
        iShareWith: Boolean(r.i_share_with),
        // A day, as the sender's phone saw it, and only from somebody who
        // shares with this reader.
        seen: r.shares_with_me ? (r.seen ?? null) : null,
        circles: circleOf.get(r.id) ?? [],
      }))
      // Alphabetical and nothing else (I-38): any order that moved with what
      // somebody did would be a ranking with its numbers filed off.
      .sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()) || a.id.localeCompare(b.id));
    return json(200, { me: { id: me.id, public: me.public }, people, circles });
  }

  async function release(me, other) {
    if (!/^[0-9a-f]{32}$/.test(other)) return json(400, { error: "Not somebody." });
    await db.batch([
      q("delete from box where (owner = ? and partner = ?) or (owner = ? and partner = ?)", me.id, other, other, me.id),
      q("delete from link where (owner = ? and partner = ?) or (owner = ? and partner = ?)", me.id, other, other, me.id),
    ]);
    return json(200, { ok: true });
  }

  async function leave(me, circle) {
    await db.batch([
      q(
        "delete from box where (owner = ? and partner in (select partner from link where owner = ? and via = ?)) " +
          "or (partner = ? and owner in (select owner from link where partner = ? and via = ?))",
        me.id, me.id, circle, me.id, me.id, circle,
      ),
      q("delete from link where (owner = ? or partner = ?) and via = ?", me.id, me.id, circle),
      q("delete from member where circle = ? and reader = ?", circle, me.id),
      q("delete from circle where id = ? and not exists (select 1 from member where circle = ?)", circle, circle),
    ]);
    return json(200, { ok: true });
  }

  // ---- boxes ---------------------------------------------------------------

  async function publish(me, body) {
    const day = String(body?.day ?? "");
    if (!DAY.test(day)) return json(400, { error: "A box carries the day it was sealed, as YYYY-MM-DD." });
    const boxes = Array.isArray(body?.boxes) ? body.boxes : null;
    if (!boxes || boxes.length > MAX_BOXES) return json(400, { error: "A publish is a list of boxes." });
    const allowed = new Set(
      (await q("select partner from link where owner = ?", me.id).all()).results.map((r) => r.partner),
    );
    const statements = [q("delete from box where owner = ?", me.id)];
    let kept = 0;
    for (const b of boxes) {
      const partner = String(b?.partner ?? "");
      const sealed = String(b?.sealed ?? "");
      // Only to somebody this reader shares with: a box for anybody else is
      // dropped, not stored, whatever the phone thought.
      if (!allowed.has(partner) || sealed.length === 0 || sealed.length > MAX_BOX) continue;
      statements.push(q("insert into box (owner, partner, sealed, day) values (?, ?, ?, ?)", me.id, partner, sealed, day));
      kept++;
    }
    await db.batch(statements);
    return json(200, { kept });
  }

  async function unpublish(me) {
    await q("delete from box where owner = ?", me.id).run();
    return json(200, { ok: true });
  }

  async function collect(me) {
    const rows = (
      await q(
        "select box.owner as from_id, box.sealed, box.day from box join link on link.owner = box.owner and link.partner = box.partner where box.partner = ?",
        me.id,
      ).all()
    ).results;
    return json(200, { boxes: rows.map((r) => ({ from: r.from_id, sealed: r.sealed, day: r.day })) });
  }

  // ---- leaving -------------------------------------------------------------

  async function signOut(request) {
    const token = bearer(request);
    if (token) await q("delete from session where token_hash = ?", await sha256(token)).run();
    return json(200, { ok: true });
  }

  async function forget(me) {
    // Everything, in one batch: the account, every session, every link and
    // box either way, every invitation, and every group membership.
    await db.batch([
      q("delete from box where owner = ? or partner = ?", me.id, me.id),
      q("delete from link where owner = ? or partner = ?", me.id, me.id),
      q("delete from invite where owner = ?", me.id),
      q("delete from member where reader = ?", me.id),
      q("delete from circle where not exists (select 1 from member where member.circle = circle.id)"),
      q("delete from session where reader = ?", me.id),
      q("delete from reader where id = ?", me.id),
    ]);
    return json(200, { ok: true });
  }

  // ---- the page a QR opens -------------------------------------------------

  function joinPage(codeText) {
    let shown = "";
    try {
      shown = JSON.parse(brain.partyCode(codeText)).shown;
    } catch {
      return html(404, page("That is not a Saekhi code.", ""));
    }
    const plain = shown.replace("-", "");
    return html(
      200,
      page(
        "Somebody wants to study with you on Saekhi.",
        `<p class="code">${shown}</p>
         <p><a class="open" href="intent://join/${plain}#Intent;scheme=elevenx;package=com.constellation.constellation;end">Open in Saekhi</a></p>
         <p class="soft">Or open Saekhi, go to <b>You</b>, then <b>Study with someone</b>, and type the code.</p>`,
      ),
    );
  }

  // ---- routing ---------------------------------------------------------------

  async function fetch(request) {
    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";
    const method = request.method.toUpperCase();

    try {
      if (method === "GET" && path === "/") return json(200, { host: "Saekhi party", ok: true });
      const join = /^\/j\/([0-9A-Za-z-]{8,12})$/.exec(path);
      if (method === "GET" && join) return joinPage(join[1]);

      const body = ["POST", "PUT"].includes(method) ? await readJson(request) : null;
      if (body === undefined) return json(400, { error: "The body is not JSON, or it is too large." });

      if (method === "POST" && path === "/v1/sign-in") return signIn(body);
      if (method === "POST" && path === "/v1/sign-in/verify") return verify(body);
      if (method === "POST" && path === "/v1/sign-out") return signOut(request);

      const me = await who(request);
      if (!me) return json(401, { error: "Sign in again." });

      if (method === "PUT" && path === "/v1/key") return setKey(me, body);
      if (method === "GET" && path === "/v1/party") return party(me);
      if (method === "POST" && path === "/v1/invites") return mint(me, body);
      const invite = /^\/v1\/invites\/([0-9A-Za-z-]{8,12})(\/accept)?$/.exec(path);
      if (invite && method === "GET" && !invite[2]) return preview(me, invite[1]);
      if (invite && method === "POST" && invite[2]) return accept(me, invite[1], body);
      if (invite && method === "DELETE" && !invite[2]) return withdraw(me, invite[1]);
      const person = /^\/v1\/people\/([0-9a-f]{32})$/.exec(path);
      if (person && method === "DELETE") return release(me, person[1]);
      const circle = /^\/v1\/circles\/([0-9a-f]{24})\/me$/.exec(path);
      if (circle && method === "DELETE") return leave(me, circle[1]);
      if (method === "PUT" && path === "/v1/boxes") return publish(me, body);
      if (method === "DELETE" && path === "/v1/boxes") return unpublish(me);
      if (method === "GET" && path === "/v1/boxes") return collect(me);
      if (method === "DELETE" && path === "/v1/me") return forget(me);
      return json(404, { error: "Nothing here." });
    } catch (e) {
      // Never the stack, and never the request: a request can carry a token.
      return json(500, { error: "The host could not do that just now." });
    }
  }

  return { fetch };
}

// ---- helpers ---------------------------------------------------------------------

/** What a failed send may say about itself: the service and its status, from
 * the mailers in worker.mjs, and nothing else a thrown error might carry. */
function mailFault(error) {
  const said = String(error?.message ?? "");
  return /^(brevo|resend) \d{3}( [a-z_]{1,40})?$/.test(said) || said === "MAIL=log outside DEV" ? said : "unreachable";
}

/** A name somebody offered: trimmed, one line, at most forty characters, and
 * never empty. */
function cleanName(value) {
  const name = String(value ?? "")
    .replace(/[\u0000-\u001f\u007f]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  return name ? Array.from(name).slice(0, MAX_NAME).join("") : "";
}

async function readJson(request) {
  const text = await request.text();
  if (text.length > 4 * 1024 * 1024) return undefined;
  if (text.trim() === "") return {};
  try {
    return JSON.parse(text);
  } catch {
    return undefined;
  }
}

function bearer(request) {
  const header = request.headers.get("authorization") ?? "";
  const match = /^Bearer ([0-9a-f]{64})$/.exec(header.trim());
  return match ? match[1] : null;
}

function json(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });
}

function html(status, body) {
  return new Response(body, {
    status,
    headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" },
  });
}

function page(title, inner) {
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Saekhi</title>
<style>
  :root { --ground:#f0f1f2; --ink:#111214; --soft:#54565c; }
  @media (prefers-color-scheme: dark) { :root { --ground:#050506; --ink:#ecedef; --soft:#9b9da4; } }
  body { margin:0; background:var(--ground); color:var(--ink); font:17px/1.5 system-ui, sans-serif; }
  main { max-width:420px; margin:0 auto; padding:56px 20px; }
  h1 { font:600 26px/1.25 Georgia, serif; margin:0 0 24px; }
  .code { font:600 34px/1 ui-monospace, monospace; letter-spacing:.12em; margin:0 0 28px; }
  .open { display:inline-block; background:var(--ink); color:var(--ground); padding:14px 26px; border-radius:999px; text-decoration:none; font-weight:600; }
  .soft { color:var(--soft); font-size:15px; margin-top:28px; }
</style></head>
<body><main><h1>${title}</h1>${inner}</main></body></html>`;
}
