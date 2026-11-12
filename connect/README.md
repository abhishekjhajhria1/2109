# connect

The connector host (ADR-0089 §5): the server an AI app talks to when a reader
connects Saekhi to it, and the drop box the phone publishes into.

## What it owns

- **The MCP endpoint**, `POST /mcp/<studied|notes|day>/<secret>`: JSON-RPC over
  HTTP (MCP's Streamable HTTP transport, answered as single JSON responses).
  Two tools for *What you studied*, three for *Your notes*, three for *Your
  day* (ADR-0175), all read-only.
- **The drop box**, `PUT` and `DELETE /copy/<slot>`: the phone's sealed copy,
  authorised by the phone's write secret.

## What it never holds

- **A connector's secret.** It arrives inside an app's request, opens that
  request's copy, and is dropped. The store holds `slot -> sealed copy` and the
  hash of the write secret, nothing else.
- **Anything it decided.** What a connector lends is built on the phone by the
  core (`crates/core/src/connect.rs`). This words it for a model, and the
  syllabus never passes through here.

## Files

| File | What |
|---|---|
| `src/handler.mjs` | Everything: routing, MCP, the tools, publishing. Takes the core and the store as arguments, so Node can test it |
| `src/worker.mjs` | The Worker: hands `handler.mjs` the extension's WASM core and the KV namespace. **Imports the extension's build in place**, so there is no third compiled core to go stale |
| `wrangler.jsonc` | The Worker's config. The KV id is filled in by `stand-up.cjs` |
| `stand-up.cjs` | Logs in, makes the KV namespace, deploys, checks. Run once |
| `test/host.cjs` | The whole round trip with the real core: 40 checks |

## Checks

```bash
node connect/test/host.cjs      # needs target/wasm-nodetest (extension/test/smoke.cjs has the command)
```

The Worker bundles to about 1.2 MB (400 KB gzipped): `npx wrangler deploy
--dry-run` from this directory builds it without deploying.

## Traps

- **Observability stays off** (`wrangler.jsonc`). A secret is the last part of
  the address an app calls, so request logs would be a list of keys.
- **The extension's WASM must be fresh** before a deploy, because this Worker
  runs it. `node tools/core-freshness.cjs` says so.
- Runbook: `docs/runbooks/connect-an-ai-app.md`. GitHub deploys it with the
  WASM it builds (ADR-0148, `docs/runbooks/switch-on-the-servers.md`).
