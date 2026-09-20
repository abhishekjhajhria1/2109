// The extension, in a real Chrome.
//
// **Everything else in this directory runs the extension against fakes.**
// `worker.cjs` executes the real `background.js` against a hand-written
// `chrome` object and a hand-written IndexedDB, and it is a good test - it
// bites when the sequence bug is reintroduced. What it cannot see is the half
// of the extension that is Chrome:
//
// - a manifest Chrome refuses to load at all
// - WASM instantiating inside a real service worker
// - a content script injected into a page, in its own isolated world
// - real IndexedDB, and whether what was written survives the worker being
//   killed - which MV3 does aggressively and on its own schedule
// - `URL.createObjectURL` and the `<a download>` click, which is the only way
//   an archive leaves the browser
//
// WHAT-WE-ARE-BUILDING.md listed all of those under "written, and never run"
// from 30 Aug to 20 Sep 2026. This is what ran them.
//
// ## How the extension gets in
//
// Not `--load-extension`: Chrome 138 removed it, and the flag now fails
// **silently** - the browser starts, the switch is ignored, and the only sign
// is that no service-worker target ever appears. The route that works is the
// CDP `Extensions.loadUnpacked`, behind `--enable-unsafe-extension-debugging`.
//
// ## Skipping
//
// No Chrome, or no `extension/vendor/brain/` - prints SKIP and exits 0, the
// same as `vendor.cjs`. A green step that says SKIP is how anybody learns the
// check exists; a red one on a machine with no browser teaches people to
// ignore it.

const { spawn } = require("child_process");
const http = require("http");
const path = require("path");
const fs = require("fs");
const os = require("os");

const EXT_DIR = path.resolve(__dirname, "..");
const PROFILE = fs.mkdtempSync(path.join(os.tmpdir(), "constellation-chrome-"));
const PORT = 9222 + (process.pid % 300);
const SITE = 8800 + (process.pid % 300);

/** Where a Chrome lives on each platform CI or a laptop might be. */
const CANDIDATES = [
  process.env.CHROME_PATH,
  process.env.CHROME,
  "C:/Program Files/Google/Chrome/Application/chrome.exe",
  "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
  "/usr/bin/google-chrome",
  "/usr/bin/google-chrome-stable",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
].filter(Boolean);

const CHROME = CANDIDATES.find((c) => {
  try {
    return fs.existsSync(c);
  } catch {
    return false;
  }
});

if (!CHROME) {
  console.log("SKIP  no Chrome found. Set CHROME_PATH to run this.");
  process.exit(0);
}
if (!fs.existsSync(path.join(EXT_DIR, "vendor/brain/brain_bg.wasm"))) {
  console.log(
    "SKIP  extension/vendor/brain/ is not built - see " +
      "docs/runbooks/build-and-load-the-extension.md"
  );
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

/** An article worth extracting: enough prose that the density heuristic has a
 *  real choice to make between the body and the furniture around it. */
const PARAGRAPH =
  "Conditional probability is the probability of an event given that another " +
  "event has occurred. Bayes' theorem follows from it directly, and every " +
  "data sufficiency question involving two dependent events is really a " +
  "question about this.";

const PAGE =
  '<!doctype html><html><head><meta charset="utf-8">' +
  "<title>Conditional probability, and why Bayes needs it</title></head>" +
  '<body><nav>Home About Contact</nav><article><h1>Conditional probability</h1>' +
  Array.from({ length: 40 }, (_, i) => "<p>" + PARAGRAPH + " (" + i + ")</p>").join("") +
  "</article><footer>Copyright</footer></body></html>";

function connect(url) {
  return new Promise((resolve, reject) => {
    const socket = new WebSocket(url);
    socket.onopen = () => resolve(socket);
    socket.onerror = () => reject(new Error("could not open " + url));
  });
}

/** A minimal CDP client: send a command, await its reply, collect events. */
function rpc(socket) {
  let next = 1;
  const pending = new Map();
  const events = [];
  socket.onmessage = (message) => {
    const msg = JSON.parse(message.data);
    if (msg.id && pending.has(msg.id)) {
      pending.get(msg.id)(msg);
      pending.delete(msg.id);
    } else if (msg.method) {
      events.push(msg);
    }
  };
  return {
    events,
    contextId: undefined,
    send(method, params = {}) {
      const id = next++;
      socket.send(JSON.stringify({ id, method, params }));
      return new Promise((resolve) => pending.set(id, resolve));
    },
    /** Evaluates in `contextId` when one is set - the content script's world. */
    async run(expression) {
      const params = {
        expression,
        awaitPromise: true,
        returnByValue: true,
        userGesture: true,
      };
      if (this.contextId !== undefined) params.contextId = this.contextId;
      const reply = await this.send("Runtime.evaluate", params);
      const details = reply.result && reply.result.exceptionDetails;
      if (details) {
        return {
          threw: (details.exception && details.exception.description) || details.text,
        };
      }
      return reply.result && reply.result.result && reply.result.result.value;
    },
  };
}

/** Console errors and uncaught exceptions seen on a target so far. */
function errorsOn(client) {
  const found = [];
  for (const event of client.events) {
    if (event.method === "Runtime.exceptionThrown") {
      const d = event.params.exceptionDetails;
      found.push((d.exception && d.exception.description) || d.text);
    }
    if (event.method === "Runtime.consoleAPICalled" && event.params.type === "error") {
      found.push((event.params.args || []).map((a) => a.value ?? a.description).join(" "));
    }
    if (event.method === "Log.entryAdded" && event.params.entry.level === "error") {
      found.push(event.params.entry.text);
    }
  }
  client.events.length = 0;
  return found;
}

const newTarget = (url) =>
  fetch("http://127.0.0.1:" + PORT + "/json/new?" + url, { method: "PUT" }).then((r) =>
    r.json()
  );

async function main() {
  const site = http
    .createServer((_, response) => {
      response.writeHead(200, { "content-type": "text/html; charset=utf-8" });
      response.end(PAGE);
    })
    .listen(SITE);

  const chrome = spawn(
    CHROME,
    [
      "--remote-debugging-port=" + PORT,
      "--user-data-dir=" + PROFILE,
      "--no-first-run",
      "--no-default-browser-check",
      // The only route that still loads an unpacked extension (see the header).
      "--enable-unsafe-extension-debugging",
      "--remote-allow-origins=*",
      "--headless=new",
      // CI containers run as root with no user namespaces.
      ...(process.platform === "linux" ? ["--no-sandbox"] : []),
      "about:blank",
    ],
    { stdio: ["ignore", "ignore", "pipe"] }
  );
  let stderr = "";
  chrome.stderr.on("data", (d) => (stderr += d));

  const done = (code) => {
    try {
      chrome.kill();
    } catch {}
    site.close();
    // Best-effort: on Windows, Chrome still holds `CrashpadMetrics-active.pma`
    // for a moment after being killed, and a left-behind temp directory is not
    // worth failing a green run over.
    try {
      fs.rmSync(PROFILE, { recursive: true, force: true, maxRetries: 3 });
    } catch {}
    process.exit(code);
  };

  let version = null;
  for (let attempt = 0; attempt < 60 && !version; attempt++) {
    await sleep(400);
    try {
      version = await (await fetch("http://127.0.0.1:" + PORT + "/json/version")).json();
    } catch {}
  }
  if (!version) {
    console.log("FAILED to reach Chrome's debugger.\n" + stderr.slice(0, 2000));
    return done(1);
  }
  console.log(version.Browser + "\n");

  const browser = rpc(await connect(version.webSocketDebuggerUrl));
  const loaded = await browser.send("Extensions.loadUnpacked", { path: EXT_DIR });
  const id = loaded.result && loaded.result.id;
  ok(!!id, "Chrome accepts the manifest and loads the extension");
  if (!id) {
    console.log("  " + JSON.stringify(loaded.error || loaded));
    return done(1);
  }

  let targets = [];
  for (let attempt = 0; attempt < 30; attempt++) {
    targets = await (await fetch("http://127.0.0.1:" + PORT + "/json/list")).json();
    if (targets.some((t) => t.type === "service_worker" && t.url.includes(id))) break;
    await sleep(400);
  }
  const worker = targets.find((t) => t.type === "service_worker" && t.url.includes(id));
  ok(!!worker, "the service worker starts");
  if (!worker) return done(1);

  const swClient = rpc(await connect(worker.webSocketDebuggerUrl));
  await swClient.send("Runtime.enable");
  await swClient.send("Log.enable");
  await sleep(2000);
  const swErrors = errorsOn(swClient);
  ok(
    swErrors.length === 0,
    "the core instantiates inside it with no error" +
      (swErrors.length ? ": " + swErrors[0].slice(0, 200) : "")
  );

  // ---- the content script, on a page served over HTTP ---------------------
  const pageTarget = await newTarget("http://localhost:" + SITE + "/article");
  const page = rpc(await connect(pageTarget.webSocketDebuggerUrl));
  await page.send("Runtime.enable");
  await page.send("Log.enable");
  await sleep(3500);

  const isolated = page.events
    .filter((e) => e.method === "Runtime.executionContextCreated")
    .map((e) => e.params.context)
    .find((c) => c.auxData && c.auxData.type === "isolated");
  ok(!!isolated, "the content script is injected into its own isolated world");
  page.contextId = isolated && isolated.id;
  errorsOn(page);

  const mounted = await page.run(
    "JSON.stringify(!!document.getElementById('__constellation_pill'))"
  );
  ok(mounted === "true", "and mounts its shadow host on the page");

  // ---- extraction, on a DOM Chrome built ----------------------------------
  const extracted = await page.run(
    "(async () => { const m = await import(chrome.runtime.getURL('src/lib/extract.js'));" +
      " const e = await m.extract(document, location.href);" +
      " return JSON.stringify({ title: e.title, words: e.words, kind: e.kind," +
      " hash: !!e.contentHash }); })()"
  );
  const found = typeof extracted === "string" ? JSON.parse(extracted) : {};
  ok(found.title === "Conditional probability", "extraction finds the title");
  ok(found.words > 1000, "and the article body rather than the nav and footer");
  ok(found.hash === true, "and hashes what it read");

  // ---- the save path, end to end ------------------------------------------
  const save =
    "(async () => { const m = await import(chrome.runtime.getURL('src/lib/extract.js'));" +
    " const e = await m.extract(document, location.href);" +
    " return JSON.stringify(await chrome.runtime.sendMessage({ cmd: 'save', extracted: e })); })()";

  const saved = JSON.parse(String(await page.run(save)));
  ok(saved.ok === true && !!saved.capture, "a save reaches the core and comes back with a capture");

  const twice = JSON.parse(String(await page.run(save)));
  ok(
    twice.already && twice.already.id === saved.capture,
    "saving the same page again is a sentence about the first one, not a second row"
  );

  // ---- the popup, drawn by a real renderer --------------------------------
  const popupTarget = await newTarget("chrome-extension://" + id + "/src/popup.html");
  const popup = rpc(await connect(popupTarget.webSocketDebuggerUrl));
  await popup.send("Runtime.enable");
  await popup.send("Log.enable");
  await sleep(3500);
  const popupErrors = errorsOn(popup);
  ok(
    popupErrors.length === 0,
    "the popup draws with no console error" +
      (popupErrors.length ? ": " + popupErrors[0].slice(0, 300) : "")
  );

  const shown = await popup.run("JSON.stringify((document.body.innerText || '').trim())");
  ok(
    String(shown).includes("Today"),
    "and it is the app rather than an error page"
  );

  const inbox = String(
    await popup.run(
      "chrome.runtime.sendMessage({ cmd: 'inbox' }).then(r => JSON.stringify(r))"
    )
  );
  ok(inbox.includes("Conditional probability"), "what was saved is in the inbox");

  // ---- review -------------------------------------------------------------
  const graded = String(
    await popup.run(
      "(async () => { const due = await chrome.runtime.sendMessage({ cmd: 'dueCards' });" +
        " const first = (due.cards || due)[0];" +
        " if (!first) return JSON.stringify({ skip: true });" +
        " return JSON.stringify(await chrome.runtime.sendMessage(" +
        " { cmd: 'grade', card: first.card, grade: 2, tookMs: 4200 })); })()"
    )
  );
  ok(!graded.includes("error"), "a card can be graded: " + graded.slice(0, 80));

  // ---- the export, which has never left a browser before ------------------
  const exported = String(
    await popup.run(
      "(async () => { try {" +
        " const r = await chrome.runtime.sendMessage({ cmd: 'exportArchive' });" +
        " const text = r.text || r.archive || JSON.stringify(r);" +
        " const url = URL.createObjectURL(new Blob([text], { type: 'application/json' }));" +
        " const a = document.createElement('a'); a.href = url; a.download = 'brain.json';" +
        " document.body.appendChild(a); a.click(); a.remove(); URL.revokeObjectURL(url);" +
        " return JSON.stringify({ bytes: text.length });" +
        " } catch (e) { return JSON.stringify({ threw: String(e) }); } })()"
    )
  );
  const archive = JSON.parse(exported);
  ok(
    !archive.threw && archive.bytes > 100,
    "an archive can be built, blob-urled and clicked (" + exported + ")"
  );

  // ---- MV3's whole hazard -------------------------------------------------
  const live = (await (await fetch("http://127.0.0.1:" + PORT + "/json/list")).json()).find(
    (t) => t.type === "service_worker" && t.url.includes(id)
  );
  if (live) {
    await browser.send("Target.closeTarget", { targetId: live.id });
    await sleep(1500);
    const after = String(
      await popup.run(
        "chrome.runtime.sendMessage({ cmd: 'inbox' }).then(r => JSON.stringify(r))" +
          ".catch(e => JSON.stringify({ threw: String(e) }))"
      )
    );
    ok(
      after.includes("Conditional probability"),
      "the worker is killed, restarts, replays the log, and still holds the capture"
    );
  }

  console.log("\n" + (fail === 0 ? "ALL PASS" : "FAILED") + `  (${pass} passed, ${fail} failed)`);
  done(fail === 0 ? 0 : 1);
}

main().catch((error) => {
  console.log("harness error: " + (error && error.stack));
  try {
    fs.rmSync(PROFILE, { recursive: true, force: true, maxRetries: 3 });
  } catch {}
  process.exit(1);
});
