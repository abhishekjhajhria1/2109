// The extension's camera: the real extension, in a real Chrome, photographed.
//
//   node extension/test/camera.cjs        writes target/extension-camera/*.png
//
// **It asserts nothing**, like the app's camera (`app/test/shots/shots.dart`),
// and for the same reason it is not in the sweep: its job is to make pictures a
// person reads, and a picture that changed is not a failure. The preview
// gallery (`preview.cjs`) draws a *fixture* written on 2 Sep 2026 with today's
// stylesheet; this draws what ships, after a reader has actually used it -
// chosen a path, kept four pages, graded cards - in both themes.
//
// Loads the extension the way `browser.cjs` does (CDP `Extensions.loadUnpacked`
// behind `--enable-unsafe-extension-debugging`, because Chrome 138 removed
// `--load-extension`), and skips the same way when Chrome or the core is absent.

const { spawn } = require("child_process");
const http = require("http");
const path = require("path");
const fs = require("fs");
const os = require("os");

const EXT_DIR = path.resolve(__dirname, "..");
const OUT = path.resolve(__dirname, "../../target/extension-camera");
const PROFILE = fs.mkdtempSync(path.join(os.tmpdir(), "11x-camera-"));
const PORT = 9322 + (process.pid % 300);
const SITE = 8900 + (process.pid % 300);

const CHROME = [
  process.env.CHROME_PATH,
  "C:/Program Files/Google/Chrome/Application/chrome.exe",
  "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
  "/usr/bin/google-chrome",
  "/usr/bin/chromium",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
].find((c) => c && fs.existsSync(c));

if (!CHROME) {
  console.log("SKIP  no Chrome found. Set CHROME_PATH to run this.");
  process.exit(0);
}
if (!fs.existsSync(path.join(EXT_DIR, "vendor/brain/brain_bg.wasm"))) {
  console.log("SKIP  extension/vendor/brain/ is not built.");
  process.exit(0);
}
fs.mkdirSync(OUT, { recursive: true });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Four articles a GMAT candidate might plausibly keep, each with enough prose
// for the extractor to find the body rather than the furniture.
const ARTICLES = {
  "/fractions": ["Why dividing by a fraction flips it", "A fraction is a division that has not been carried out yet, and dividing by one is multiplying by its reciprocal because both undo the same operation."],
  "/primes": ["Prime factorisation, and the counting trick behind it", "Every integer greater than one breaks into primes in exactly one way, and adding one to each exponent and multiplying counts its factors."],
  "/percent": ["Percent change: the whole moved", "A percentage is a fraction with 100 underneath. Percent change goes wrong when the whole that the change is measured against quietly changes."],
  "/ratio": ["Ratios as shapes, not sizes", "A ratio compares two quantities without saying how big either is, so 3:4 becomes 3k and 4k and every sharing problem becomes one unknown."],
};
const page = (title, body) =>
  '<!doctype html><html><head><meta charset="utf-8"><title>' + title + "</title>" +
  "<style>body{font:18px/1.6 Georgia,serif;max-width:680px;margin:40px auto;padding:0 20px;color:#222;background:#fbfaf7}" +
  "nav,footer{font:13px system-ui;color:#888}</style></head><body><nav>Home · Quant · About</nav><article><h1>" + title + "</h1>" +
  Array.from({ length: 24 }, (_, i) => "<p>" + body + (i % 3 === 0 ? " It is the idea most practice sets assume you already hold." : "") + "</p>").join("") +
  "</article><footer>© a study blog</footer></body></html>";

function connect(url) {
  return new Promise((resolve, reject) => {
    const socket = new WebSocket(url);
    socket.onopen = () => resolve(socket);
    socket.onerror = () => reject(new Error("could not open " + url));
  });
}

function rpc(socket) {
  let next = 1;
  const pending = new Map();
  const events = [];
  socket.onmessage = (message) => {
    const msg = JSON.parse(message.data);
    if (msg.id && pending.has(msg.id)) {
      pending.get(msg.id)(msg);
      pending.delete(msg.id);
    } else if (msg.method) events.push(msg);
  };
  return {
    events,
    contextId: undefined,
    send(method, params = {}) {
      const id = next++;
      socket.send(JSON.stringify({ id, method, params }));
      return new Promise((resolve) => pending.set(id, resolve));
    },
    async run(expression) {
      const params = { expression, awaitPromise: true, returnByValue: true, userGesture: true };
      if (this.contextId !== undefined) params.contextId = this.contextId;
      const reply = await this.send("Runtime.evaluate", params);
      const details = reply.result && reply.result.exceptionDetails;
      if (details) return { threw: (details.exception && details.exception.description) || details.text };
      return reply.result && reply.result.result && reply.result.result.value;
    },
  };
}

const newTarget = (url) =>
  fetch("http://127.0.0.1:" + PORT + "/json/new?" + url, { method: "PUT" }).then((r) => r.json());

async function shoot(client, name, { width, height, dark }) {
  // A background tab has its transitions and animation frames frozen, so a
  // shot of it catches a navbar half way between two tabs, forever.
  await client.send("Page.bringToFront");
  await client.send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 2, mobile: false });
  await client.send("Emulation.setEmulatedMedia", {
    features: [{ name: "prefers-color-scheme", value: dark ? "dark" : "light" }],
  });
  await sleep(700);
  const shot = await client.send("Page.captureScreenshot", { format: "png" });
  const file = path.join(OUT, name + "-" + (dark ? "dark" : "light") + ".png");
  fs.writeFileSync(file, Buffer.from(shot.result.data, "base64"));
  console.log("  wrote " + path.relative(process.cwd(), file));
}

async function main() {
  const site = http
    .createServer((request, response) => {
      const [title, body] = ARTICLES[request.url] || ARTICLES["/fractions"];
      response.writeHead(200, { "content-type": "text/html; charset=utf-8" });
      response.end(page(title, body));
    })
    .listen(SITE);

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
      "--hide-scrollbars",
      ...(process.platform === "linux" ? ["--no-sandbox"] : []),
      "about:blank",
    ],
    { stdio: ["ignore", "ignore", "pipe"] }
  );
  const done = (code) => {
    try { chrome.kill(); } catch {}
    site.close();
    try { fs.rmSync(PROFILE, { recursive: true, force: true, maxRetries: 3 }); } catch {}
    process.exit(code);
  };

  let version = null;
  for (let i = 0; i < 60 && !version; i++) {
    await sleep(400);
    try { version = await (await fetch("http://127.0.0.1:" + PORT + "/json/version")).json(); } catch {}
  }
  if (!version) { console.log("could not reach Chrome"); return done(1); }

  const browser = rpc(await connect(version.webSocketDebuggerUrl));
  const loaded = await browser.send("Extensions.loadUnpacked", { path: EXT_DIR });
  const id = loaded.result && loaded.result.id;
  if (!id) { console.log("the extension did not load: " + JSON.stringify(loaded)); return done(1); }
  await sleep(2500);

  // ---- a reader a week in -------------------------------------------------
  const popupTarget = await newTarget("chrome-extension://" + id + "/src/popup.html");
  const popup = rpc(await connect(popupTarget.webSocketDebuggerUrl));
  await popup.send("Runtime.enable");
  await popup.send("Page.enable");
  await sleep(2500);
  await popup.run("chrome.runtime.sendMessage({ cmd: 'chooseExams', wanted: ['gmat'] })");

  for (const route of Object.keys(ARTICLES)) {
    const t = await newTarget("http://localhost:" + SITE + route);
    const c = rpc(await connect(t.webSocketDebuggerUrl));
    await c.send("Runtime.enable");
    await sleep(3500);
    // The *last* isolated world: the first can belong to the about:blank a new
    // tab starts on, where extraction reads an empty document - four "Untitled"
    // saves with one hash, refused as duplicates of each other.
    const isolated = c.events
      .filter((e) => e.method === "Runtime.executionContextCreated")
      .map((e) => e.params.context)
      .filter((ctx) => ctx.auxData && ctx.auxData.type === "isolated")
      .pop();
    if (isolated) {
      c.contextId = isolated.id;
      await c.run(
        "(async () => { const m = await import(chrome.runtime.getURL('src/lib/extract.js'));" +
          " const e = await m.extract(document, location.href);" +
          " return JSON.stringify(await chrome.runtime.sendMessage({ cmd: 'save', extracted: e })); })()"
      );
    }
    if (route === "/ratio") {
      // Leave the last page open for the page shots below.
      var article = { target: t, client: c };
    } else {
      await browser.send("Target.closeTarget", { targetId: t.id });
    }
  }

  const graded = await popup.run(
    "(async () => { const due = await chrome.runtime.sendMessage({ cmd: 'dueCards' });" +
      " const cards = (due.cards || due).slice(0, 6); const grades = [3, 3, 2, 3, 1, 4];" +
      " for (let i = 0; i < cards.length; i++) await chrome.runtime.sendMessage(" +
      " { cmd: 'grade', card: cards[i].card, grade: grades[i], tookMs: 4000 + i * 900 });" +
      " return cards.length; })()"
  );
  console.log("seeded: GMAT Focus, 4 pages kept, " + graded + " cards graded\n");

  // ---- the popup ----------------------------------------------------------
  await popup.run("location.reload()");
  await sleep(2500);
  for (const dark of [false, true]) {
    await popup.run("location.reload()");
    await sleep(1800);
    await shoot(popup, "popup-today", { width: 372, height: 600, dark });
    await popup.run("document.querySelector('[data-pane=map]').click()");
    await sleep(900);
    await shoot(popup, "popup-map", { width: 372, height: 600, dark });
    await popup.run("document.querySelector('[data-pane=library]').click()");
    await sleep(900);
    await shoot(popup, "popup-library", { width: 372, height: 600, dark });
    await popup.run("document.querySelector('[data-pane=today]').click()");

    // The review card, and a concept's workings - the two screens with the
    // most minutes in them.
    await popup.run("(document.querySelector('#companion-plan .row') || document.querySelector('#today-rows button.row'))?.click()");
    await sleep(1200);
    await shoot(popup, "popup-review", { width: 372, height: 600, dark });
    await popup.run("document.getElementById('review-quit')?.click()");
    await popup.run("document.querySelector('#next-rows .row')?.click()");
    await sleep(1200);
    await shoot(popup, "popup-workings", { width: 372, height: 600, dark });
    await popup.run("document.getElementById('workings-close')?.click()");

    // Noticing a drift (ADR-0099): the setting, opened to name places, and
    // scrolled to - it sits below the fold of the setup screen.
    await popup.run("document.getElementById('companion-tune')?.click()");
    await sleep(900);
    await popup.run(
      "(() => { document.querySelector('#drift-choices [data-value=yes]')?.click();" +
        " document.getElementById('drift-places').value = 'youtube.com, reddit.com';" +
        " document.getElementById('drift-choices').scrollIntoView({ block: 'start' }); })()"
    );
    await sleep(600);
    await shoot(popup, "popup-drift", { width: 372, height: 600, dark });
    await popup.run("location.reload()");
    await sleep(1500);
  }

  // ---- the page -----------------------------------------------------------
  if (article) {
    const c = article.client;
    await c.send("Page.enable");
    c.contextId = undefined;
    for (const dark of [false, true]) {
      await shoot(c, "page-pill", { width: 900, height: 620, dark });
    }
  }

  // ---- the two full tabs --------------------------------------------------
  for (const name of ["todo", "fading"]) {
    const t = await newTarget("chrome-extension://" + id + "/src/" + name + ".html");
    const c = rpc(await connect(t.webSocketDebuggerUrl));
    await c.send("Page.enable");
    await sleep(1800);
    for (const dark of [false, true]) await shoot(c, name, { width: 720, height: 760, dark });
  }

  console.log("\nRead them: " + path.relative(process.cwd(), OUT));
  done(0);
}

main().catch((error) => {
  console.log("camera error: " + (error && error.stack));
  try { fs.rmSync(PROFILE, { recursive: true, force: true, maxRetries: 3 }); } catch {}
  process.exit(1);
});
