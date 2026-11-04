// The party host as a Cloudflare Worker (ADR-0096).
//
// Everything that decides anything is in `handler.mjs`; this file only hands
// it the core, the database and a mailer. The core is the extension's own
// WASM build, imported in place as the connector host does, so there is no
// fourth compiled core for `tools/core-freshness.cjs` to lose track of.
//
// ## The mailer
//
// Sign-in is by a six-digit code sent to the reader's email, so this host has
// to send mail - and Cloudflare's own sending needs the paid Workers plan
// (ADR-0096). So it sends through a mail service's HTTP API, chosen by the
// `MAIL` variable:
//
// - `brevo` (the default) - free for 300 emails a day, and it can send from a
//   single address the owner verifies, so **no domain is needed**;
// - `resend` - free for 100 a day, but only from a domain the owner holds;
// - `log` - prints the mail instead of sending it. **Only with `DEV=1`**, for
//   `wrangler dev` on this machine; a deployed host with `MAIL=log` and no
//   `DEV` refuses to send rather than dropping sign-in codes on the floor.
//
// The service's key is a Worker secret (`MAIL_KEY`), never a variable, and
// never in this repository. `MAIL_FROM` is the address mail comes from.

import { initSync, partyCode, partyCodeMint } from "../../extension/vendor/brain/brain.js";
import wasm from "../../extension/vendor/brain/brain_bg.wasm";
import { partyHost } from "./handler.mjs";

initSync({ module: wasm });

const brain = { partyCode, partyCodeMint };

/** What was "sent" under `MAIL=log`, newest last, for `GET /dev/outbox`. */
const outbox = [];

function mailer(env) {
  const kind = env.MAIL || "brevo";
  const from = env.MAIL_FROM || "";
  if (kind === "log") {
    return {
      async send(message) {
        if (env.DEV !== "1") throw new Error("MAIL=log outside DEV");
        outbox.push({ ...message, at: Date.now() });
        console.log(`[mail to ${message.to}] ${message.subject}`);
      },
    };
  }
  if (kind === "resend") {
    return {
      async send({ to, subject, text }) {
        const response = await fetch("https://api.resend.com/emails", {
          method: "POST",
          headers: { authorization: `Bearer ${env.MAIL_KEY}`, "content-type": "application/json" },
          body: JSON.stringify({ from, to: [to], subject, text }),
        });
        if (!response.ok) throw new Error(`resend ${response.status}`);
      },
    };
  }
  return {
    async send({ to, subject, text }) {
      const response = await fetch("https://api.brevo.com/v3/smtp/email", {
        method: "POST",
        headers: { "api-key": env.MAIL_KEY ?? "", "content-type": "application/json", accept: "application/json" },
        body: JSON.stringify({
          sender: { email: from, name: "Saekhi" },
          to: [{ email: to }],
          subject,
          textContent: text,
        }),
      });
      if (!response.ok) {
        // Brevo's own word for it ("unauthorized" is almost always its IP
        // blocking: docs/known-traps.md), never its message, which can echo
        // an address.
        const said = await response.json().catch(() => ({}));
        const code = typeof said.code === "string" && /^[a-z_]{1,40}$/.test(said.code) ? ` ${said.code}` : "";
        throw new Error(`brevo ${response.status}${code}`);
      }
    },
  };
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (env.DEV === "1" && url.pathname === "/dev/outbox") {
      return new Response(JSON.stringify(outbox), { headers: { "content-type": "application/json" } });
    }
    return partyHost({ brain, db: env.DB, mail: mailer(env), origin: url.origin }).fetch(request);
  },
};
