# Build and load the extension

**When:** first time setting up, or after any change under `crates/`.
**Time:** about three minutes.
**You need:** rustup, Node, and Chrome (or any Chromium — Edge, Brave, Arc).

## Steps

### 1. One-time tooling

```bash
rustup target add wasm32-unknown-unknown
npm install -g wasm-pack
```

`wasm-pack` from npm ships a prebuilt binary, which is why it is the one
named here. **`cargo install wasm-pack` does not work on this repo's pinned
toolchain** - it pulls in `windows-sys`, which the GNU host in
`rust-toolchain.toml` cannot build, and that host was chosen deliberately so
nobody needs Visual Studio Build Tools to run the tests. The same reason
`crates/server` uses `tiny_http` rather than axum.

If the npm shim will not launch under Git Bash, the binary itself is at
`$(npm root -g)/wasm-pack/binary/wasm-pack.exe` and runs fine.

### 2. Build the core into the extension

```bash
cd crates/wasm
wasm-pack build --target web --out-dir ../../extension/vendor/brain \
  --out-name brain --release
cd ../.. && node tools/core-freshness.cjs --record --profile release
```

The `--record` is not optional bookkeeping: `tools/core-freshness.cjs` runs
in the sweep and in CI, and without a stamp it reports this bundle as built
from an unrecorded core. That is deliberate - an extension carrying last
week's core answers last week's questions, and nothing else in the repo
would notice.

**In a cloud session** (found 5 Dec 2026) `wasm-pack` fails fetching
binaryen 117 from GitHub releases, and the distribution's `wasm-opt` is too
old (108) for this core. Take binaryen from npm instead and put it first on
`PATH` for the build:

```bash
npm install --prefix /tmp/binaryen --no-save binaryen@117.0.0
PATH=/tmp/binaryen/node_modules/.bin:$PATH wasm-pack build --target web \
  --out-dir ../../extension/vendor/brain --out-name brain --release
```

Expect roughly 2 MB of `.wasm` (2,024,296 bytes on 5 Dec 2026; it was 400 KB
in September, and grows with the core). `--target web` is required: the `bundler`
target emits imports no bundler-free extension can resolve, and `nodejs` emits
CommonJS a service worker cannot load.

### 3. Load it

1. Open `chrome://extensions`
2. Turn on **Developer mode** (top right)
3. **Load unpacked** → select the `extension/` folder
4. Pin it, so the badge is visible

### 4. Try it

- Open any article and press <kbd>Alt</kbd>+<kbd>S</kbd> → a toast appears
  bottom-right with the reading time.
- Select a paragraph → a **Send to brain** button appears under it.
- Right-click → **Save this page** / **Send selection to brain**.
- Click the toolbar icon → Today shows what is waiting; Library lists it.
- Open **Map** and press a star → that concept's workings page.
- Save five things → the disclosure ladder offers highlighting.

## Verify

The badge shows the inbox count. The popup's Today pane reports the same number
and a total reading time. Both come from the same `today()` call, so they cannot
disagree — if they do, something is very wrong.

Two checks run without a browser, and both should pass before you load
anything.

**The wiring check** needs no build at all and takes a moment:

```bash
node extension/test/wiring.cjs
```

It compares the manifest against the code: that every file the manifest names
exists, that every `chrome.runtime.getURL` target is web-accessible, that
nothing is web-accessible for no reason, that every import resolves, and that
the permissions match the APIs actually called. Every one of those fails *only*
in a browser otherwise, usually silently.

## Reviewing

The review flow is a mode, not a pane: it covers the popup including the navbar,
because a navigation control you can press mid-card is one that loses your place.

- **Enter it** from Today's *Due for review* row.
- **Space** reveals the answer; pressed again it grades *Good*.
- **1 - 4** grade Again / Hard / Good / Easy once the answer is showing.
- **Esc** leaves at any point, and leaving costs nothing: every grade is
  appended and persisted the instant it is given, so there is no session on
  disk to go stale.
- **Again** re-queues the card at the end of the session. That is this file's
  policy, not the scheduler's - the core has no learning steps and its shortest
  honest interval is a day. See ADR-0010.

The close screen reports a census diff and nothing else. If you are tempted to
add a streak to it, read ADR-0009 section 3 first.

## The companion

One observation, then what to do with the time. It appears on Today, under the
headline, and it is hidden far more often than it is shown — silence is the
common case and it is correct.

- **Tune it** from *Tune this* under the companion block: tone, the days and
  hour you mean to work, and whether it may notice you are free.
- **Three tones.** `plain` states it and stops, `warm` is kind about it, `roast`
  is blunt and allowed to be funny. Tone changes the *wording only* — never
  which observation fires, never what is true (I-21).
- **Each observation is made once, ever.** Shown, not clicked: a `NoticeShown`
  op is written the moment it is put in front of you.
- **It speaks first only if you let it.** With no routine set it never sends a
  notification. With one, at most one a day, inside that window.
- **Nothing is watched by default.** `brain.mayWatch()` is false until a
  `WatchingAllowed` op says otherwise. The signal is `chrome.idle` — the machine
  going idle to active — and nothing else. It cannot see your applications.

To see it say something without waiting a fortnight, save six things and review
nothing: that fires `reading_without_reviewing`. Switch the tone to *roast* to
watch the same finding change clothes.

### What gets better with use

Three things calibrate to you rather than to a constant (ADR-0016), and all
three are plain arithmetic over the log — no model, testable, offline:

- **What counts as "away"** comes from the median gap between your own visits.
  A daily user has vanished after three days; a fortnightly one has not.
- **What counts as "slow"** is against your own median answer time, so being
  consistently careful is a temperament rather than a finding.
- **The plan follows what you actually open.** Take four videos and videos lead;
  never take one and they move down — never banned, and one click promotes them
  back. The only feedback signal in the system is a click, never a question.

**Three observations stay silent until they are true.** `best_hour` needs 40+
reviews and a real 15-point gap, `known_rhythm` and `never_takes_these` need
about a week of showing up. That is not pacing — the evidence does not exist for
a new user, and a confident sentence with a meaningless number in it is worse
than silence. See I-23.

To test the notification path without waiting for the routine window, open the
service worker console (`chrome://extensions` → **service worker**) and call
`chrome.alarms.create("companion-check", { when: Date.now() + 1000 })` — but
note it will still refuse to speak outside the routine window or twice in a day,
because those checks are in `considerSpeaking`, not in the alarm.

**The icons are generated.** `chrome.notifications` requires an `iconUrl`, so
without them the companion is mute:

```bash
node tools/make-logo.cjs        # from the repo root, and it draws all three surfaces
```

## Opening a workings page

How one thing works, drawn at your own temperature. Like Review it is a mode
rather than a pane, and for the opposite reason: Review covers the navbar so you
cannot lose your place mid-card, this covers it because it has its own place to
lose - every name on the page opens its own page, and the trail is the
navigation.

- **Enter it** by pressing any star on the Map, or any concept under *Up next*
  on Today. The cursor changes over a star; nothing else advertises it yet, which
  is the open question in `DECISIONS.md`.
- **Every name is a door**, including the one named in the gap sentence.
- **Esc** goes back one page, and closes when there is nowhere left to go back
  to. **Close** always leaves outright.
- **Opening a page you have never opened lights its star** - a `Seen` touch, and
  only when the concept was unlit, so the log stays quiet if you wander. Nothing
  about the page's content is stored. This is why the Map looks different when
  you come back out of one.
- **Sections you do not see are empty, not broken.** Most concepts today have
  only `Requires` edges, so `Inside it` and `Shown by` usually have nothing to
  draw. See `DECISIONS.md`.

A gap is **named, never a gate**: a principle you do not hold is called out in
one sentence and pointed at, and the page still renders in full. If you are
tempted to hide the page until the prerequisites are met, read ADR-0013 section
3 first - the one property this surface has that the roadmap does not is that
you can open it anywhere.

**The smoke test** exercises the WASM boundary, and needs the nodejs-target
build:

```bash
cd crates/wasm
wasm-pack build --target nodejs --out-dir ../../target/wasm-nodetest   --out-name brain --release
cd ../.. && node extension/test/smoke.cjs
```

That runs the same call sequence the service worker uses - cold start, append,
query, restart-and-replay, migrate - and ends with `ALL PASS`.

Note the `cd`: `wasm-pack` reads the manifest at the path you run it from, and
from the repo root it finds the virtual workspace manifest and stops with
`missing field 'package'`.

## Without touching a mouse

`node extension/test/browser.cjs` loads this extension into a real Chrome and
drives it: the manifest accepted, the service worker started, WASM instantiated
inside it, the content script in its own isolated world, extraction off a real
DOM, a save into real IndexedDB, dedup on the second save, the popup drawn with
no console error, a card graded, an archive blob-urled and clicked, and all of
it surviving the worker being killed. Sixteen checks, about fifteen seconds.

It needs the `--target web` bundle from step 2 - not the nodejs one the smoke
test loads - and SKIPs with exit 0 when either that or a browser is missing.

**Two things to know before debugging it by hand:**

- **`--load-extension` does not work any more.** Chrome 138 removed it, and the
  flag now fails *silently*: the browser starts, the switch is ignored, and the
  only sign is that no service-worker target ever appears. The harness uses the
  CDP `Extensions.loadUnpacked` instead, behind
  `--enable-unsafe-extension-debugging`.
- **A content script has its own execution context.** Evaluating an expression
  in the page's main world finds no `chrome.runtime` at all - that is the point
  of the isolation, and it looks exactly like the extension not being there.
  The harness finds the context whose `auxData.type` is `isolated`.

This does not replace loading it by hand. It cannot see what a page looks like.

## Where the logs are

Three separate consoles, and mixing them up wastes a lot of time:

| Code | Console |
|---|---|
| `background.js` | `chrome://extensions` → **service worker** link under the card |
| `content.js` | The page's own DevTools console |
| `popup.js` | Right-click the popup → **Inspect** (it closes otherwise) |

Everything logs with a `[constellation]` prefix.

## If it goes wrong

**"Service worker registration failed."** Almost always a syntax error or a bad
import path in `background.js`. Open the service worker console for the real
message.

**WASM fails to instantiate.** Check that `manifest.json` still carries
`'wasm-unsafe-eval'` in `content_security_policy.extension_pages`. Without it
Chrome blocks the module with a CSP error rather than a useful one.

**"Receiving end does not exist."** The content script is not in that tab. Either
the page is one Chrome forbids (`chrome://`, the Web Store, some PDF viewers), or
the extension was reloaded and the tab was not. Reload the tab.

**Nothing saves, no error.** Check that the message listener in `background.js`
still `return true`s. Without it the channel closes before the async reply and
the popup receives `undefined` — silently.

**Popup shows a schema-mismatch message.** Stored ops were written by a build
speaking a *newer* `SCHEMA_VERSION` than this one. Older logs migrate forward on
load and need no action - the service worker console logs which steps ran. A
newer log is refused rather than guessed at, because migrating backwards would
drop fields. The honest options are to run a newer build or clear storage. To
clear, open the service worker console and run:

```js
chrome.runtime.sendMessage({ cmd: "resetEverything" })
```

**This deletes the op log permanently.** It is the one thing in the system that
cannot be rebuilt from anything else.

**Changes not taking effect.** Rebuilding the WASM does not reload the
extension. Hit the reload icon on the card in `chrome://extensions`, then reload
any open tabs so they pick up the new content script.
