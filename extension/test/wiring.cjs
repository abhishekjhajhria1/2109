// Static check that the manifest and the code agree.
//
// Everything here fails *only* in a real browser otherwise, and usually
// silently: a dynamic import that resolves to nothing, a script the manifest
// names but nobody wrote, a resource exposed to every website for no reason.
// Those are the most expensive bugs in an extension, because the feedback loop
// is "load it, click around, notice something did not happen".
//
// Needs no build and no browser:
//
//   node extension/test/wiring.cjs
//
// It is deliberately separate from smoke.cjs, which needs a WASM build first.
// This one should be runnable at any moment, including on a broken tree.

const fs = require("fs");
const path = require("path");

const ROOT = path.join(__dirname, "..");
const manifest = JSON.parse(fs.readFileSync(path.join(ROOT, "manifest.json"), "utf8"));

let failures = 0;
function check(label, condition, detail = "") {
  if (condition) { console.log(`  ok    ${label}`); }
  else { console.log(`  FAIL  ${label} ${detail}`); failures++; }
}

const exists = (rel) => fs.existsSync(path.join(ROOT, rel));

/** Every .js under src/, relative to the extension root, with its contents. */
function sources(dir = "src") {
  return fs.readdirSync(path.join(ROOT, dir), { withFileTypes: true }).flatMap((entry) => {
    const rel = `${dir}/${entry.name}`;
    if (entry.isDirectory()) return sources(rel);
    if (!entry.name.endsWith(".js")) return [];
    return [{ rel, code: fs.readFileSync(path.join(ROOT, rel), "utf8") }];
  });
}

const files = sources();

// --- the manifest points at files that exist ---

check("service worker exists", exists(manifest.background.service_worker),
  manifest.background.service_worker);
check("service worker is a module",
  manifest.background.type === "module",
  "background.js uses `import`, which needs type: module");
check("popup exists", exists(manifest.action.default_popup));

for (const entry of manifest.content_scripts ?? []) {
  for (const js of entry.js ?? []) check(`content script exists: ${js}`, exists(js));
}

// --- dynamic imports resolve, and are allowed to ---
//
// A content script importing an extension file needs that file listed in
// web_accessible_resources. Without it the import rejects at runtime and the
// only symptom is that saving quietly stops working.

const wars = (manifest.web_accessible_resources ?? []).flatMap((w) => w.resources ?? []);
const covered = (rel) =>
  wars.some((pattern) => new RegExp(`^${pattern.split("*").map(
    (part) => part.replace(/[.+?^${}()|[\]\\]/g, "\\$&")).join(".*")}$`).test(rel));

// Only the content script needs this. It is the one context that runs inside a
// page, so it is the one whose reach into the bundle the page's origin governs.
// The worker and the popup are extension pages and can already read every file
// they ship with - a notification icon resolved with `getURL` from the worker
// needs no entry, and adding one would put a fingerprinting beacon on every
// site for nothing. Demanding it there is how a check trains people to widen
// web_accessible_resources until it means nothing.
const contentScripts = new Set(
  (manifest.content_scripts ?? []).flatMap((entry) => entry.js ?? [])
);

const requested = new Set();
for (const { rel, code } of files) {
  const fromAPage = contentScripts.has(rel);

  for (const [, asked] of code.matchAll(/getURL\(\s*["'`]([^"'`]+)["'`]\s*\)/g)) {
    check(`getURL target exists: ${asked}`, exists(asked), `asked for by ${rel}`);

    if (!fromAPage) continue;
    requested.add(asked);
    check(`getURL target is web-accessible: ${asked}`, covered(asked),
      `${rel} runs inside a page, so it must appear in web_accessible_resources`);
  }
}

// --- and nothing is exposed that nobody asked for ---
//
// Every web-accessible file lets any page on the internet detect that this
// extension is installed. The bundle used to expose the whole WASM directory,
// which the service worker reaches by relative import and never needed.

for (const pattern of wars) {
  check(`web-accessible resource is used: ${pattern}`,
    [...requested].some((asked) => covered(asked)),
    "listed in the manifest but no getURL call wants it - it is pure fingerprinting surface");
}

// --- static imports resolve ---

for (const { rel, code } of files) {
  for (const [, spec] of code.matchAll(/^\s*import\s+[^"'`]*from\s*["']([^"']+)["']/gm)) {
    if (!spec.startsWith(".")) continue;
    const resolved = path.posix.normalize(path.posix.join(path.posix.dirname(rel), spec));
    check(`import resolves: ${spec}`, exists(resolved), `from ${rel}`);
  }
}

// --- the two settings that break WASM and messaging silently ---

check("CSP still allows WASM",
  (manifest.content_security_policy?.extension_pages ?? "").includes("wasm-unsafe-eval"),
  "without it Chrome blocks the module with a CSP error, not a useful one");

const worker = files.find((f) => f.rel === manifest.background.service_worker.replace(/^\//, ""));
check("message listener keeps the channel open",
  /onMessage\.addListener\([\s\S]*?return true;/.test(worker.code),
  "without `return true` the channel closes before the async reply and callers get undefined");

// --- every way in reaches something that answers ---
//
// A shortcut or a menu item declared in the manifest and unhandled in the
// worker is the quietest failure this extension can have: the keystroke does
// nothing, the menu item does nothing, and there is no error anywhere to say
// why. `save-selection` had a menu item and no shortcut for months.

for (const name of Object.keys(manifest.commands ?? {})) {
  if (name.startsWith("_execute")) continue;
  check(`shortcut is handled: ${name}`,
    new RegExp(`"${name}"`).test(worker.code),
    "declared in the manifest with nothing in the worker that answers to it");
}

// And the other direction: a branch in the page that nothing in the worker
// ever asks for is dead code that reads as a working feature.
const pageScript = files.find((f) => f.rel === "src/content.js");
const branches = [...pageScript.code.matchAll(/cmd === "([a-zA-Z]+)"/g)].map((m) => m[1]);
check("the page has branches to check", branches.length > 0);
for (const cmd of new Set(branches)) {
  check(`something asks the page for ${cmd}`,
    new RegExp(`"${cmd}"`).test(worker.code),
    "the page answers this and nothing in the worker ever sends it");
}

// --- permissions are declared for the APIs actually called ---
//
// The reverse of the usual audit: an API called without its permission throws,
// and a permission held without a caller slows Chrome Web Store review and
// widens the install prompt for nothing.

const all = files.map((f) => f.code).join("\n");
const granted = new Set(manifest.permissions ?? []);

// APIs that throw without their permission.
const NEEDS_PERMISSION = ["alarms", "notifications", "contextMenus", "scripting", "idle"];

// `chrome.tabs` is deliberately absent, and it is the one worth writing down:
// it *looks* like it needs the `tabs` permission and does not. `create` needs
// nothing; `sendMessage` needs a host permission for that tab, not this one;
// `query` works either way, and populates `url` and `title` for any tab we hold
// a host permission over - which `<all_urls>` covers. Declaring `tabs` anyway
// would widen the install prompt and buy nothing.

for (const api of NEEDS_PERMISSION) {
  const used = new RegExp(`chrome\\.${api}\\.`).test(all);
  if (used) {
    check(`permission declared for chrome.${api}`, granted.has(api),
      "the call throws without it");
  } else if (granted.has(api)) {
    check(`permission is used: ${api}`, false,
      "declared but never called - unused permissions slow Web Store review");
  }
}

// `storage` has no detectable call site: it is reached through lib/db.js and
// IndexedDB, so check it is held rather than that it is called.
check("storage permission held", granted.has("storage"));
check("unlimitedStorage held for the op log", granted.has("unlimitedStorage"),
  "the log is append-only and never trimmed, so the default quota is a deadline");

// --- every page's ids, controls and commands line up ---
//
// `document.getElementById` returns null for a typo, and null does not throw
// until something touches it - usually three calls later, inside a handler,
// with a message naming neither the id nor the file. This is the cheapest check
// in the suite and it catches the most annoying class of bug in the popup.
//
// Every extension page, not only the popup. These were written against
// `popup.*` by name, so the moment a second page existed it could reach a
// missing id or send a command nobody handles and the suite would stay green.

const pages = [
  { name: "popup", html: manifest.action.default_popup, js: "src/popup.js" },
  { name: "fading", html: "src/fading.html", js: "src/fading.js" },
  { name: "todo", html: "src/todo.html", js: "src/todo.js" },
];

const sent = new Set();

for (const page of pages) {
  const present = exists(page.html) && exists(page.js);
  check(`${page.name}: page and script both exist`, present);
  if (!present) continue;

  const html = fs.readFileSync(path.join(ROOT, page.html), "utf8");
  const js = files.find((f) => f.rel === page.js);

  // A stylesheet or script the page names and nobody wrote. The browser
  // resolves these relative to the page and fails silently on both.
  const dir = path.posix.dirname(page.html);
  for (const [, href] of html.matchAll(/<link\b[^>]*href="([^"]+)"/g)) {
    check(`${page.name}: stylesheet exists: ${href}`, exists(path.posix.join(dir, href)));
  }
  for (const [, src] of html.matchAll(/<script\b[^>]*src="([^"]+)"/g)) {
    check(`${page.name}: script exists: ${src}`, exists(path.posix.join(dir, src)));
  }

  const declaredIds = new Set([...html.matchAll(/\bid="([^"]+)"/g)].map((m) => m[1]));
  const askedIds = new Set([...js.code.matchAll(/\$\("([^"]+)"\)/g)].map((m) => m[1]));
  const missingIds = [...askedIds].filter((id) => !declaredIds.has(id));

  check(`${page.name}.js reaches ${askedIds.size} ids, all of which exist`,
    missingIds.length === 0,
    missingIds.length ? `missing from ${page.html}: ${missingIds.join(", ")}` : "");

  // --- every button with an id does something ---
  //
  // A control the markup declares and the code never reaches is not a bug the
  // browser reports: it renders perfectly and does nothing when pressed. Three
  // of them shipped that way once - the review overlay's Esc, its Done, and the
  // card you tap to reveal - and all three passed the id check above, because
  // the ids existed. Existing is not the same as being wired.

  const buttonIds = [...html.matchAll(/<button\b[^>]*\bid="([^"]+)"/g)].map((m) => m[1]);
  const inert = buttonIds.filter((id) => !js.code.includes(`"${id}"`));

  check(`${page.name}: ${buttonIds.length} buttons with ids, all reached from ${page.js}`,
    inert.length === 0,
    inert.length ? `declared but never referenced: ${inert.join(", ")}` : "");

  for (const [, cmd] of js.code.matchAll(/\bask\("([^"]+)"/g)) sent.add(cmd);
}

// --- every command any page sends has a handler ---
//
// An unknown command does not throw either: the worker replies with an error
// object the caller has to remember to inspect. Better to fail here.

const handlerBlock = worker.code.slice(worker.code.indexOf("const handlers = {"));
const handled = new Set([...handlerBlock.matchAll(/^\s{2}async (\w+)\(/gm)].map((m) => m[1]));
const unhandled = [...sent].filter((cmd) => !handled.has(cmd));

check(`the pages send ${sent.size} commands, all of which are handled`,
  unhandled.length === 0,
  unhandled.length ? `no handler in the worker for: ${unhandled.join(", ")}` : "");

const popupHtml = fs.readFileSync(path.join(ROOT, manifest.action.default_popup), "utf8");

// --- anything that sets `display` also says how to hide itself ---
//
// An author `display` value outranks the UA sheet's `[hidden] { display: none }`,
// so `element.hidden = true` on one of these does nothing at all. The sliver had
// exactly this bug once; the review overlay would be a much worse place for it.

const popupCss = fs.readFileSync(path.join(ROOT, "src/popup.css"), "utf8");

// Every class on an element that ships `hidden` in the markup, plus the ones
// only ever hidden from JavaScript, which the HTML cannot reveal. Derived
// rather than listed so a new overlay is covered the day it is added - the
// hand-maintained version of this list is the version that goes stale exactly
// when someone adds the overlay that needed it.
const hiddenClasses = new Set([".sky", ".veil"]);
// `(?=...)`, not a character class: consuming the `>` after a bare `hidden`
// let `[^>]*` run on into the NEXT tag, so the classes of whatever followed a
// hidden element were counted as hidden too (found 29 Sep 2026, when a hidden
// div was followed by a `.dial`).
for (const [, attrs] of popupHtml.matchAll(/<\w+([^>]*\shidden(?=[\s/>])[^>]*)>/g)) {
  const classes = /class="([^"]+)"/.exec(attrs);
  for (const name of classes ? classes[1].split(/\s+/) : []) hiddenClasses.add(`.${name}`);
}

for (const selector of hiddenClasses) {
  const setsDisplay = new RegExp(`\\${selector}\\s*\\{[^}]*display:`).test(popupCss);
  if (!setsDisplay) continue;
  check(`${selector}[hidden] is hidden explicitly`,
    new RegExp(`\\${selector}\\[hidden\\]`).test(popupCss),
    "an author display value outranks the UA [hidden] rule");
}

console.log(failures === 0 ? "\nALL PASS" : `\n${failures} FAILURE(S)`);
process.exit(failures === 0 ? 0 : 1);
