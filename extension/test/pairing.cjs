// The browser and the phone, over a real socket, through a real Chrome.
//
// Link v2 (ADR-0190): the phone here answers `/link/v2/{hello,reveal,exchange}`
// and refuses `/link/v1/*` by name, as the phone's listener does, so a worker
// still asking for v1 fails here rather than on somebody's Wi-Fi.
//
// `worker.cjs` already runs the real exchange between two real cores - the
// worker's pairing, its two cursors and sealed ops crossing both ways - and it
// is the better test of the *protocol*. What it cannot test is the one thing
// `docs/runbooks/pair-the-phone-and-the-browser.md` names as unprovable:
//
//   > **Chrome may not allow it.** Chrome's Local Network Access work gates
//   > requests from *web pages* to private addresses, and it is not documented
//   > what it does for an extension holding host permissions. [...] This is the
//   > one part of the design that could not be proved in a test.
//
// It can now. This stands a phone up on this machine's own private LAN address
// on a real TCP socket, backed by the same WASM core the phone runs through C,
// and drives a real Chrome's service worker through `pairPhone`,
// `confirmPhone` and `reachPhone` - `fetch` to a private address, from an
// extension, in the browser people actually use.
//
// **What this does not prove:** that two *different machines* can reach each
// other. Client isolation on campus and hotel Wi-Fi is real and no test on one
// machine can see it. What is proved is that Chrome does not refuse the
// request, and that the transport agrees with the protocol.
//
// SKIPs with exit 0 when there is no Chrome, no `vendor/brain/`, no
// nodejs-target build, or no private IPv4 on this machine.

const { spawn } = require("child_process");
const http = require("http");
const path = require("path");
const fs = require("fs");
const os = require("os");
const crypto = require("crypto");

const EXT_DIR = path.resolve(__dirname, "..");
const ROOT = path.resolve(EXT_DIR, "..");
const NODE_BUILD = path.join(ROOT, "target/wasm-nodetest/brain.js");
const PROFILE = fs.mkdtempSync(path.join(os.tmpdir(), "constellation-pair-"));
const PORT = 9600 + (process.pid % 200);

const CHROME = [
  process.env.CHROME_PATH,
  process.env.CHROME,
  "C:/Program Files/Google/Chrome/Application/chrome.exe",
  "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
  "/usr/bin/google-chrome",
  "/usr/bin/google-chrome-stable",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
].filter(Boolean).find((c) => {
  try {
    return fs.existsSync(c);
  } catch {
    return false;
  }
});

/**
 * This machine's own private IPv4.
 *
 * Must be a real LAN address, not `127.0.0.1`: loopback is exactly the case
 * Chrome's Local Network Access rules treat differently, so a test on
 * loopback would prove the opposite of what is wanted. The phone's own
 * version of this rule is the core's, since link v2: `pick_address` in
 * `crates/link/src/lib.rs`, which also ranks interfaces (ADR-0190).
 */
function privateAddress() {
  for (const addresses of Object.values(os.networkInterfaces())) {
    for (const a of addresses || []) {
      if (a.family !== "IPv4" || a.internal) continue;
      const [p, q] = a.address.split(".").map(Number);
      const priv =
        p === 10 ||
        (p === 172 && q >= 16 && q <= 31) ||
        (p === 192 && q === 168) ||
        (p === 169 && q === 254);
      if (priv) return a.address;
    }
  }
  return null;
}

if (!CHROME) {
  console.log("SKIP  no Chrome found. Set CHROME_PATH to run this.");
  process.exit(0);
}
if (!fs.existsSync(path.join(EXT_DIR, "vendor/brain/brain_bg.wasm"))) {
  console.log("SKIP  extension/vendor/brain/ is not built.");
  process.exit(0);
}
if (!fs.existsSync(NODE_BUILD)) {
  console.log(
    "SKIP  target/wasm-nodetest is not built - the phone here needs a core too:\n" +
      "      cd crates/wasm && wasm-pack build --target nodejs \\\n" +
      "        --out-dir ../../target/wasm-nodetest --out-name brain --release"
  );
  process.exit(0);
}
const HOST = privateAddress();
if (!HOST) {
  console.log("SKIP  this machine has no private IPv4 - nothing to listen on.");
  process.exit(0);
}

let pass = 0;
let fail = 0;
const ok = (condition, what) => {
  if (condition) {
    pass++;
    console.log("  ok    " + what);
  } else {
    fail++;
    console.log("  FAIL  " + what);
  }
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---- the phone -----------------------------------------------------------

/** The phone's own listener: the three v2 paths, backed by a real core. */
function standUpAPhone() {
  const wasm = require(NODE_BUILD);
  const brain = new wasm.Brain();
  const secret = "2a".repeat(32);
  const publicKey = JSON.parse(wasm.linkPublic(secret)).public;
  const nonce = "0f".repeat(32);

  // Something saved on the phone, so ops have to cross in both directions.
  brain.append(
    wasm.captureSavedOp(
      "op-phone-1",
      1_790_000_000_000,
      "cap-phone-1",
      "https://example.test/from-the-phone",
      "Saved on the phone",
      "article",
      "hash-phone-1",
      400,
      undefined
    )
  );

  // `refuse` answers the next call to its path with any status and body: the
  // answers the real listener gives on a bad day, such as a Dart exception's
  // text in a 400, which the browser must never show.
  const state = {
    pairing: true,
    asking: null,
    digits: null,
    pinned: null,
    said: null,
    paths: [],
    refuse: null,
  };

  const server = http.createServer((request, response) => {
    let body = "";
    request.on("data", (chunk) => (body += chunk));
    request.on("end", () => {
      const send = (status, text) => {
        response.writeHead(status, {
          "content-type": "application/json",
          // The phone answers a browser extension, whose origin is a
          // chrome-extension:// url. Without this the preflight fails and the
          // failure reads as "could not reach it".
          "access-control-allow-origin": "*",
          "access-control-allow-headers": "content-type,x-link-from",
        });
        response.end(text);
      };
      if (request.method === "OPTIONS") return send(204, "");

      const url = new URL(request.url, "http://" + HOST);
      const from = request.headers["x-link-from"] || "";
      state.paths.push(url.pathname);

      try {
        if (state.refuse && state.refuse.path === url.pathname) {
          const { status, body: said } = state.refuse;
          state.refuse = null;
          return send(status, said);
        }
        // The v2 listener refuses v1 by name, before trying to open anything.
        if (url.pathname.startsWith("/link/v1/")) {
          return send(426, "link v1 is gone - update Saekhi");
        }
        if (url.pathname === "/link/v2/hello") {
          if (!state.pairing) {
            return send(
              423,
              "this device is not showing its code - open Your devices on it and tap Show my code"
            );
          }
          const said = JSON.parse(body);
          state.asking = said.public;
          state.said = { name: said.name, kind: said.kind };
          const committed = JSON.parse(wasm.linkCommit(secret, said.public, nonce));
          // The listener's name is its kind word (`kindName` in link.dart),
          // so the browser is tested against what a phone really sends.
          return send(200, JSON.stringify({ ...committed, name: "Phone", kind: "phone" }));
        }
        if (url.pathname === "/link/v2/reveal") {
          const said = JSON.parse(body);
          if (said.public !== state.asking) return send(403, "say hello first");
          state.digits = JSON.parse(
            wasm.linkDigits(state.asking, publicKey, said.nonce, nonce)
          ).digits;
          return send(200, JSON.stringify({ nonce }));
        }
        if (url.pathname === "/link/v2/exchange") {
          if (!state.pinned || state.pinned !== from) {
            return send(403, "this device is not paired with that one");
          }
          // A fresh sealing nonce for every answer, as the phone draws one.
          const answered = JSON.parse(
            brain.linkAnswer(secret, from, crypto.randomBytes(24).toString("hex"), body, 200)
          );
          return send(200, answered.body);
        }
      } catch (error) {
        return send(500, String((error && error.message) || error));
      }
      send(404, "no such path");
    });
  });

  return {
    server,
    wasm,
    brain,
    state,
    /** The reader on the phone presses "They match". */
    pin: () => {
      state.pinned = state.asking;
      state.pairing = false;
    },
  };
}

// ---- CDP -----------------------------------------------------------------

const connect = (url) =>
  new Promise((resolve, reject) => {
    const socket = new WebSocket(url);
    socket.onopen = () => resolve(socket);
    socket.onerror = () => reject(new Error("could not open " + url));
  });

function rpc(socket) {
  let next = 1;
  const pending = new Map();
  socket.onmessage = (message) => {
    const msg = JSON.parse(message.data);
    if (msg.id && pending.has(msg.id)) {
      pending.get(msg.id)(msg);
      pending.delete(msg.id);
    }
  };
  return {
    send(method, params = {}) {
      const id = next++;
      socket.send(JSON.stringify({ id, method, params }));
      return new Promise((resolve) => pending.set(id, resolve));
    },
    async run(expression) {
      const reply = await this.send("Runtime.evaluate", {
        expression,
        awaitPromise: true,
        returnByValue: true,
      });
      const details = reply.result && reply.result.exceptionDetails;
      if (details) {
        return JSON.stringify({
          threw: (details.exception && details.exception.description) || details.text,
        });
      }
      return reply.result && reply.result.result && reply.result.result.value;
    },
  };
}

/** Asks the service worker to run one of its own handlers. */
const ask = (client, message) =>
  client.run(
    "chrome.runtime.sendMessage(" +
      JSON.stringify(message) +
      ").then(r => JSON.stringify(r)).catch(e => JSON.stringify({ threw: String(e) }))"
  );

async function main() {
  const phone = standUpAPhone();

  // The phone takes the first free port from PORT_BASE, and the code carries
  // which slot it took. Slot 0 is 47310.
  const SLOT = 0;
  const LISTEN = 47310 + SLOT;
  await new Promise((resolve, reject) => {
    phone.server.once("error", reject);
    phone.server.listen(LISTEN, HOST, resolve);
  });
  const code = JSON.parse(phone.wasm.linkWhere(HOST, SLOT)).code;
  console.log("a phone at " + HOST + ":" + LISTEN + ", code " + code + "\n");

  const chrome = spawn(
    CHROME,
    [
      "--remote-debugging-port=" + PORT,
      "--user-data-dir=" + PROFILE,
      "--no-first-run",
      "--no-default-browser-check",
      "--enable-unsafe-extension-debugging",
      "--remote-allow-origins=*",
      "--headless=new",
      ...(process.platform === "linux" ? ["--no-sandbox"] : []),
      "about:blank",
    ],
    { stdio: ["ignore", "ignore", "pipe"] }
  );

  const done = (code2) => {
    try {
      chrome.kill();
    } catch {}
    phone.server.close();
    try {
      fs.rmSync(PROFILE, { recursive: true, force: true, maxRetries: 3 });
    } catch {}
    process.exit(code2);
  };

  let version = null;
  for (let i = 0; i < 60 && !version; i++) {
    await sleep(400);
    try {
      version = await (await fetch("http://127.0.0.1:" + PORT + "/json/version")).json();
    } catch {}
  }
  if (!version) {
    console.log("FAILED to reach Chrome's debugger.");
    return done(1);
  }

  const browser = rpc(await connect(version.webSocketDebuggerUrl));
  const loaded = await browser.send("Extensions.loadUnpacked", { path: EXT_DIR });
  const id = loaded.result && loaded.result.id;
  if (!id) {
    console.log("could not load the extension: " + JSON.stringify(loaded.error));
    return done(1);
  }

  let worker = null;
  for (let i = 0; i < 30 && !worker; i++) {
    const targets = await (await fetch("http://127.0.0.1:" + PORT + "/json/list")).json();
    worker = targets.find((t) => t.type === "service_worker" && t.url.includes(id));
    if (!worker) await sleep(400);
  }
  if (!worker) {
    console.log("the service worker never started");
    return done(1);
  }
  // **Asked from an extension page, not from the worker.** A service worker
  // calling `chrome.runtime.sendMessage` has no other listener to reach and
  // fails with "Receiving end does not exist", which reads exactly like the
  // network refusal this file exists to rule out.
  const popupTarget = await fetch(
    "http://127.0.0.1:" + PORT + "/json/new?chrome-extension://" + id + "/src/popup.html",
    { method: "PUT" }
  ).then((r) => r.json());
  const sw = rpc(await connect(popupTarget.webSocketDebuggerUrl));
  await sw.send("Runtime.enable");
  await sleep(2500);

  // ---- the pairing, over the wire ---------------------------------------
  const typed = JSON.parse(await ask(sw, { cmd: "pairPhone", code }));
  ok(
    !typed.threw && !typed.error,
    "Chrome lets an extension fetch a private LAN address: " +
      JSON.stringify(typed).slice(0, 160)
  );
  if (typed.threw || typed.error) {
    console.log(
      "\n  This is the Local Network Access question in the pairing runbook,\n" +
        "  answered the wrong way. Nothing else in this file can run."
    );
    console.log("\nFAILED  (" + pass + " passed, " + (fail + 1) + " failed)");
    return done(1);
  }

  ok(
    typeof typed.digits === "string" && /^\d{3} \d{3}$/.test(typed.digits),
    "the browser has six digits to show, in two groups: " + typed.digits
  );
  ok(
    typed.digits === phone.state.digits,
    "and the phone computed the same six, independently (" + phone.state.digits + ")"
  );
  ok(
    typed.name === "Phone" && typed.kind === "phone",
    "the browser keeps the name and the kind the phone sent: " + typed.name + ", " + typed.kind
  );
  ok(
    phone.state.said && phone.state.said.kind === "browser" && Boolean(phone.state.said.name),
    "and told the phone it is a browser, by name: " + JSON.stringify(phone.state.said)
  );

  // The reader compares them and says yes on both screens.
  phone.pin();
  const confirmed = JSON.parse(await ask(sw, { cmd: "confirmPhone" }));
  ok(confirmed.ok === true, "the browser pins the phone's key only after that");

  // ---- the exchange -----------------------------------------------------
  const before = phone.brain.opCount();
  const reached = JSON.parse(await ask(sw, { cmd: "reachPhone" }));
  ok(
    !reached.threw && !reached.error,
    "a sealed exchange completes over the socket: " + JSON.stringify(reached).slice(0, 160)
  );

  const inbox = String(await ask(sw, { cmd: "inbox" }));
  ok(
    inbox.includes("Saved on the phone"),
    "what the phone had saved is now in the browser's inbox"
  );

  const again = JSON.parse(await ask(sw, { cmd: "reachPhone" }));
  ok(
    !again.threw && !again.error,
    "doing it twice in a row is not an error - the cursors carry nothing"
  );
  ok(
    phone.brain.opCount() >= before,
    "and the phone's log did not shrink (" + before + " -> " + phone.brain.opCount() + ")"
  );
  ok(
    phone.state.paths.length > 0 && phone.state.paths.every((p) => p.startsWith("/link/v2/")),
    "every request crossed on /link/v2: " + [...new Set(phone.state.paths)].join(", ")
  );

  // ---- the phone's refusals, as a browser words them ---------------------
  // Read off a real socket by a real Chrome: the phone's own body is never
  // what the reader sees. It is pinned now, so it is not showing its code.
  const hidden = JSON.parse(await ask(sw, { cmd: "pairPhone", code }));
  ok(
    hidden.error ===
      "The phone is not showing its code. On it, open You, then Your devices, and tap Show my code.",
    "a phone not showing its code (423) says where Show my code is on it: " + JSON.stringify(hidden)
  );
  phone.state.pairing = true;
  phone.state.refuse = {
    path: "/link/v2/hello",
    status: 400,
    body: "FormatException: Unexpected character (at character 1)",
  };
  const malformed = JSON.parse(await ask(sw, { cmd: "pairPhone", code }));
  phone.state.pairing = false;
  ok(
    malformed.error === "The phone answered 400.",
    "a 400 is the bare number, never the phone's exception text: " + JSON.stringify(malformed)
  );

  console.log(
    "\n" + (fail === 0 ? "ALL PASS" : "FAILED") + "  (" + pass + " passed, " + fail + " failed)"
  );
  done(fail === 0 ? 0 : 1);
}

main().catch((error) => {
  console.log("harness error: " + (error && error.stack));
  try {
    fs.rmSync(PROFILE, { recursive: true, force: true, maxRetries: 3 });
  } catch {}
  process.exit(1);
});
