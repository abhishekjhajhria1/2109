# ADR-0148: GitHub deploys the servers, and the keys stay in Cloudflare

- **Status:** Accepted - 4 Nov 2026. Built the same day: the workflow
  (`.github/workflows/deploy-hosts.yml`), `tools/deploy-hosts.cjs`, the owner's
  runbook (`docs/runbooks/switch-on-the-servers.md`). Not yet run against the
  real account: it needs the owner's Cloudflare token.
- **Date:** 2026-11-04
- **Deciders:** the owner (*"Let's make the connectors work and also the
  study group tell me what I have to do"*, 4 Nov 2026), with Claude
- **Builds on:** [ADR-0089](0089-connectors-lend-what-you-studied-to-your-own-ai.md) §5 (the connector host),
  [ADR-0096](0096-studying-with-someone-codes-sealed-boxes-and-a-free-host.md) (the party host),
  [ADR-0147](0147-saekhi-horizon-the-relay-that-holds-the-key.md) (Horizon's relay)

## Context

Three servers are written and tested and none is deployed
(`q-hosts-live`). Each had a script for the owner to run on their own
computer. Two of them, the connector host and the party host, run the core's
WASM build, which is not committed (`extension/vendor/brain/` is generated),
so running their scripts first means installing Rust, the `wasm32` target and
wasm-pack, and building the core: an afternoon for an owner who does not write
Rust, and a core on the internet as fresh as the last time someone remembered.

The party host also mails sign-in codes through Brevo, and two things about
Brevo were not written anywhere: it blocks API calls from unknown IP addresses
(Cloudflare's change constantly), and it rewrites a gmail sender to its own
domain, which mail providers treat as spam.

## Options considered

| Option | For | Against |
|---|---|---|
| The owner runs the three scripts on their computer | Already written | Rust and wasm-pack first; three logins and runs; the core deployed is whatever that computer built |
| Commit the WASM build | The scripts work without Rust | A third compiled core in git, the staleness `core-freshness.cjs` exists for |
| Cloudflare Workers Builds per server (as the site and content host do) | No token in GitHub | Its build image has no Rust; three projects to configure in the dashboard; the D1 schema still needs a step |
| **A GitHub Actions workflow with one Cloudflare token as a repository secret** | One token, one button; builds the WASM exactly as CI tests it; redeploys whenever the core changes | A token that can deploy Workers lives in GitHub |
| Keys (Anthropic, Brevo) as GitHub secrets, set by the workflow | Fully hands-off | Each key in two places, and readable by any workflow a writer adds |

## Decision

1. **`.github/workflows/deploy-hosts.yml` deploys all three servers**, by hand
   and on every push to `master` that touches `crates/`, a server, or itself.
   It builds the WASM as the Extension CI job does and runs
   `tools/deploy-hosts.cjs`. Without the `CLOUDFLARE_API_TOKEN` secret it
   says so and stops green.
2. **`tools/deploy-hosts.cjs` finds each server's store by name** (KV
   `saekhi-horizon-HORIZON`, KV `11x-connect-COPIES`, D1 `11x-party`) and makes
   it only if missing; the id goes into that checkout's config and is never
   committed, so the placeholders in `wrangler.jsonc` stay. It makes the party
   tables, deploys, asks each address whether it answers, and lists which
   secrets are still missing.
3. **Keys stay in Cloudflare.** The owner adds `ANTHROPIC_API_KEY` and
   `MAIL_KEY` as Worker secrets in the dashboard; a deploy keeps them. GitHub
   holds only the deploy token.
4. **Codes come from `codes@saekhi.com`**, with saekhi.com authenticated in
   Brevo (DKIM), and **Brevo's IP blocking is off**. The repository variable
   `PARTY_MAIL_FROM` overrides the sender.
5. **A code that could not be sent says why.** The party host answers 502
   with the mail service's status (`brevo 401 unauthorized`) instead of a
   generic 500, since its logs are off, and the code neither stands nor counts
   against the hour.
6. **`tools/build-apk.cjs` builds with the connector and party addresses**, as
   it already did with Horizon's.

## Consequences

- The owner's part is one token, one button, two keys and Brevo's setup:
  `docs/runbooks/switch-on-the-servers.md`.
- A token that can edit Workers, KV and D1 on the account sits in GitHub's
  secrets. Anyone who can push a workflow to this repository could use it;
  today that is the owner. Revisit if collaborators get write access.
- Turning Brevo's IP blocking off means a leaked Brevo key works from
  anywhere. The key is only in Cloudflare's secrets.
- `party/test/host.cjs` runs in CI now (it never had), with three new checks
  for a refused send: 47 in all.
- Tested: `tools/deploy-hosts.cjs` once against a fake Cloudflare API and a
  fake Wrangler (finding, making, the id written, the party tables, the
  missing-secret line); all three Workers bundled by Wrangler's dry run. Not yet
  run against the real account.

## Revisit when

- Someone else gets write access to the repository (the token's reach).
- The party host moves off Brevo, or Cloudflare's own email sending reaches
  the free plan.
- The owner wants a staging copy of the servers.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
