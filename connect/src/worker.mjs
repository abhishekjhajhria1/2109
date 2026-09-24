// The connector host as a Cloudflare Worker (ADR-0089 §5).
//
// Everything that decides anything is in `handler.mjs`; this file only hands it
// the core and the store. The core is the extension's own WASM build, imported
// in place rather than copied, so there is no third compiled core for
// `tools/core-freshness.cjs` to lose track of: when the extension's build is
// fresh, so is this.

import { initSync, lendOpen, lendProof, lendSlot } from "../../extension/vendor/brain/brain.js";
import wasm from "../../extension/vendor/brain/brain_bg.wasm";
import { connectHost } from "./handler.mjs";

initSync({ module: wasm });

const brain = { lendOpen, lendProof, lendSlot };

export default {
  async fetch(request, env) {
    return connectHost({ brain, store: env.COPIES }).fetch(request);
  },
};
