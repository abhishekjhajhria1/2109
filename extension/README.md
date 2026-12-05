# extension

The capture surface. MV3, plain ES modules, **no bundler and no npm install** —
load the folder unpacked and it runs.

That was a deliberate choice. A build step is one more thing to be broken at 2am,
and nothing here is large enough to need one. The only compiled artefact is the
WASM core, and that has its own command.

## Owns

Getting things out of a web page and into the op log, and showing the user what
is waiting.

## Does NOT own

- **Any decision.** Reading time, the disclosure ladder, temperatures, duplicate
  detection — all of it happens in `brain-core`. This code renders answers.
- **The op schema.** Ops are constructed here but defined in the core. When a
  shape is easy to get wrong, the core exports a builder (`captureSavedOp`)
  rather than trusting hand-written JSON.
- **Sync.** Everything is local. The server does not exist yet.

## Layout

| Path | Purpose |
|---|---|
| `manifest.json` | MV3 manifest. Note the `wasm-unsafe-eval` CSP — without it the worker cannot instantiate the core. |
| `src/background.js` | The service worker. The only context that talks to the core. |
| `src/content.js` | Runs in the page: extraction, the selection button, the toast, and the button on the page (ADR-0079) — the only one of the four with a shadow root, because it is the only one that outlives a couple of seconds. |
| `src/popup.html/css/js` | Today, Map and Library, plus the glass navbar, and the two modes that cover them: Review and Workings. |
| `src/todo.html/css/js` | What is waiting on you (ADR-0068): fading, asked for, due, left a while. Opened by clicking a companion notification; every row offers Open, Tomorrow, Done and Not today, and none is louder. |
| `src/fading.html/css/js` | What is fading, opened by clicking a companion notification. Reuses `popup.css` for tokens and type; adds only the blocks a full tab needs. |
| `src/lib/db.js` | IndexedDB. A filing cabinet with no opinions. The phone link keeps its key and its two cursors here as well, never in the op log: a log is exported and merged onto other devices, and a secret in it would be a secret in every backup (ADR-0069). |
| `src/lib/extract.js` | Readable-content heuristic and hashing. |
| `src/lib/scene.js` | Today's landscape (ADR-0094): a port of `app/lib/design/scene.dart` that draws what `brain.scene` composes, still, in the popup's sliver. **The phone's painter is the authority**; `test/scene.cjs` reads its colours and its land straight out of the Dart source so the two cannot drift quietly. |
| `src/lib/ulid.js` | Id minting. Happens here because it needs randomness, and counts upward within a millisecond so one device's ops fold in the order they were made. |
| `src/lib/when.js` | When "tonight" and the rest are. Pure, and `now` is an argument, so the awkward hours are testable. |
| `icons/` | Generated. Run `node tools/make-logo.cjs` from the repo root; do not hand-edit. |
| `fonts/` | The phone's three faces (Fraunces, IBM Plex Sans, IBM Plex Mono), copied from `app/fonts/` so the popup is set in the app's type. Extension pages only - see `fonts/README.md`, including the OFL text still owed. |
| `../tools/make-logo.cjs` | Draws the Saekhi mark for this extension *and* both app launchers, so the three cannot drift. `chrome.notifications` needs an icon or the companion is mute. |
| `vendor/brain/` | Built WASM. Regenerate it; do not edit it. Built from `crates/wasm`, an adapter over `crates/wire`. |
| `test/smoke.cjs` | Proves the WASM bridge works from JavaScript. |
| `test/wiring.cjs` | Compares the manifest against the code. Needs no build. |
| `test/preview.cjs` | Builds a design gallery from the real stylesheet over a 2 Sep fixture. The stylesheet is current; some fixture markup is not - trust the camera for what ships. |
| `test/camera.cjs` | **The extension's camera.** Loads the real extension into a real Chrome, seeds a reader (GMAT chosen, four pages kept, six cards graded) and writes the popup's panes, review, workings, the page button and both full tabs to `target/extension-camera/`, in both themes. Asserts nothing, like the app's camera; read the pictures. |
| `test/cost.cjs` | What the core costs to run. Not in CI; run it when you change a fold. |
| `test/worker.cjs` | Runs `background.js` for real, against a fake `chrome` and a fake IndexedDB. |
| `test/page.cjs` | Runs `content.js` for real against a fake DOM: the toast, the selection button, the when-chooser, Reduce Motion and focus rings. |
| `test/popup.cjs` | Runs `popup.js` for real against a fake DOM. Written 20 Sep 2026 because nothing had ever executed a line of the popup — see the trap below. |
| `test/duration.cjs` | How long a video runs, read off a page. The number that becomes the inbox's waiting total. |
| `test/fading.cjs` | What is fading, drawn: the core's order, recall floored rather than rounded, and the day nothing is fading. Needs no build. |
| `test/todo.cjs` | What is waiting on you, drawn: the core's order and words, and what Open, Tomorrow, Done and Not today each send. Needs no build. |
| `test/ulid.cjs` | Ids minted in one millisecond rise in minting order, which is what same-millisecond ops fold by. Needs no build. |
| `test/when.cjs` | When tonight, tomorrow and the weekend are, at every hour of a week. |
| `test/vendor.cjs` | Holds your built `vendor/` bundle to the core's public API. Nothing rebuilds it for you; this says when it has drifted. Skips if it is absent. |

## Build and run

```bash
# 1. Build the core into vendor/ (from crates/wasm)
wasm-pack build --target web --out-dir ../../extension/vendor/brain \
  --out-name brain --release

# 2. chrome://extensions -> Developer mode -> Load unpacked -> this folder
```

Full instructions, including how to read the service worker's console, are in
[docs/runbooks/build-and-load-the-extension.md](../docs/runbooks/build-and-load-the-extension.md).

## Traps

- **The service worker is ephemeral.** Chrome kills it after ~30s idle. It holds
  no state between wakes; every message replays the whole op log from IndexedDB
  first. That is cheap and it is the architecture working, not a workaround.
- **`return true` in the message listener is load-bearing.** Remove it and every
  async reply silently becomes `undefined` in the popup, with no error anywhere.
- **The selection button listens on `mousedown`, not `click`.** A click collapses
  the selection before the handler runs, so the thing being saved is gone.
- **`content/` is generated.** `node app/tool/sync-content.cjs` copies the
  syllabus from `content/` at the repo root. An unpacked extension cannot
  reach outside its own directory, so it needs a copy — and until it had one
  the worker ran on an empty graph: no map, no prerequisites, no deck, no
  syllabus, every one of which looks like a bug in the extension rather than
  a file nobody shipped. `--check` fails if the copy is stale; the worker
  harness asserts it arrived.
- **`vendor/brain/` is generated.** wasm-pack writes a `.gitignore` in there;
  the files must exist on disk for an unpacked load, but they are build output.
- **An author `display` outranks the UA sheet's `[hidden]`.** Any element given
  `display:` in `popup.css` needs its own `[hidden] { display: none }` or
  `element.hidden = true` does nothing at all. `wiring.cjs` derives the list of
  elements needing this from the markup rather than holding one, because a
  hand-kept list goes stale exactly when someone adds the overlay that needed it.
- **The alarm listener must stay at the top level of the worker.** Registering
  `chrome.alarms.onAlarm` after an `await` misses the event on a cold start,
  which is most of them — the worker is dead until the alarm wakes it.
- **Grade with `reviewOps`, never with the bare `cardReviewedOp`.** A syllabus
  card is not in the log until its first answer, and every projection drops a
  review of a card it has never heard of. Until 23 Sep 2026 every card graded in
  the popup was dropped that way while the ladder advanced - see
  `docs/known-traps.md`.
- **The toolbar icon never carries a count.** `badge()` clears it on every write:
  "a badge count on the icon" is refused on every surface (the `taste` skill).
- **The popup asks the core for its words and names.** The headline is
  `today.headline` (or the diagnosis, in the phone's words); concept names come
  from `titles`; the sky from `sky`, which is the whole followed path with the
  touched nodes merged in. A surface that composes its own sentence or makes a
  name from an id is a second answer (I-9), and the popup did both until
  24 Sep 2026.
- **The companion is silent most days and that is correct.** At most one
  unprompted notification a day, only inside the routine the user set, and only
  when a cue actually fires. No routine means it never speaks first.
- **Activity signals are gated on an op, not on the manifest.** The `idle`
  permission means the API *can* be called; `brain.mayWatch()` says the user
  agreed that it *should* be. Check the second one.
- **Opening a workings page can write an op.** The first time a concept's page is
  opened it records a `Seen` touch, which is what makes reading light stars. No
  page content is stored - the op says only that this concept was read about.
- **Export and import live in the popup, not the worker.** A service worker has
  no DOM, so no `URL.createObjectURL` and no anchor to click. Doing it from the
  worker would need the `downloads` permission - a third broad permission for
  one button. The popup makes the blob and reads the file; the worker only
  talks to the core. See ADR-0018.
- **The file input is clipped, not `display: none`.** Hiding it outright takes
  it and its label out of the accessibility tree, so the only control for
  restoring a backup would be invisible to a screen reader. `.hidden-file` in
  `popup.css` clips it instead: unseen, still focusable, still announced.
- **Errors from the core arrive as thrown strings**, not `Error` objects — see
  the note in `crates/wasm/src/lib.rs` on why. Wrap them at the call site.
- **A static check cannot see a function that does not exist.** On 16 Sep 2026
  `whenChoices` was extracted into `src/lib/when.js` and 271 lines of unrelated
  renderers went with it — `row`, `pip`, `chevron`, `svgOf`, `KIND_GLYPHS`,
  `conceptName`, `triageButton`, `formatMinutes`, `census`, `renderToday` —
  unexported, while `popup.js` went on calling every one of them. **The popup
  could not load for four days**, and `wiring.cjs` was green the whole time,
  because it compares the manifest and the markup against the source as *text*.
  `popup.cjs` now evaluates the module, which fails on a `ReferenceError`
  anywhere in it. The extraction commit's own message said "popup.js has no
  harness"; it does now.
- **The phone link speaks v2 (ADR-0190).** `linkTake` takes the call's
  ticket, as `brain.linkTake(secret, phone.public,
  JSON.stringify(call.ticket), body)`; the old five-argument form is gone. Write `answer.taken` to IndexedDB
  before saving `mine_after` and `theirs_after`. A 404 or 426 from the phone
  means its Saekhi is older than v2: say *update Saekhi on the phone*, not
  *open the app*. A 403 to an exchange means the phone does not have this
  browser paired - not confirmed there yet, or forgotten there - so both
  remedies are said. **The phone's own body is never shown**: its sentences
  are written for whichever device calls (*this device* reads as the browser)
  and a 400 or 5xx once carried a Dart exception's text. `refusal` in
  `background.js` words each answer the listener gives - a 423 says where Show
  my code is on the phone, a 403 to a reveal is another device asking at the
  same moment, a 408 is a phone that gave up waiting, a 503 is a phone that
  could not answer just now, unless its fixed body says its disk is full,
  which is said as *The phone is out of space…* - and any other status is
  said as *The phone answered 400.* `answer.say` is the core's sentence when
  one side is waiting on an update; show it as it is.
- **One reach at a time, and the link state changes in one step.** A save, a
  highlight, the alarm and the popup all call `reachPhone`; a second caller
  shares the reach already running, and it runs once more after, for what was
  saved meanwhile. Every write to the link state goes through `changeLink`,
  and a reach writes only its cursors and status into the phone stored *now*:
  if the reader forgot it, or paired another, while the phone was answering,
  the reach stops and writes nothing. It used to save back what it read when
  it started, and a forgotten phone came back. The same phone forgotten and
  paired again counts as another: every They match stores a fresh `pairing`
  mark, and a reach compares it as well as the key (a phone pinned before the
  mark has none, and is one pairing).
- **A write that fails lets the brain go, dead.** If `putOp` fails - after
  `linkTake`, an import or a plain `record` - the brain in memory holds an op
  the disk does not, and the next exchange would take nothing and move the
  cursor past it. `letGo` marks that brain and drops it from the cache, so the
  next wake replays IndexedDB and the unmoved cursors ask for the rest again.
  Dropping it from the cache alone was not enough: a save between two writes
  went on writing with it while a second brain woke from the disk, both gave
  out the same positions, and one op replaced the other. So every write asks
  `alive` first (a handler that finds its brain let go answers *a save just
  before this one failed, so this was not kept*), a `linkTake` or `import`
  that throws after changing the brain lets it go too, and **`putOp` adds and
  never puts**: a position already on disk is refused out loud, never
  overwritten.
- **The phone's name is its kind word.** The listener answers hello with
  *Phone*, *Tablet* or *Laptop*, so the popup words the device from `kind`
  (*your phone*, *your tablet*) and uses `name` only when it says more.
- **Marking a page for later is a capture, never a bare url.** `remindHere`
  saves the page first and then asks when, because `ReminderSet` names a
  capture — reminding somebody about a page they never saved would put its
  address and title into the log through a second door.

## Tests

```bash
node --check src/background.js      # after copying to .mjs; see the runbook
node extension/test/smoke.cjs       # needs the nodejs-target build first
node extension/test/worker.cjs      # runs the worker itself; same build
node extension/test/popup.cjs       # runs the popup itself; needs no build
node extension/test/page.cjs        # runs the content script; needs no build
```

**Still not verified in a browser**, but no longer entirely unrun. `worker.cjs`
executes the real `background.js` against a fake `chrome` and a fake IndexedDB,
so the module graph, the top-level listener registration, every message handler
and the save → persist → restart → replay cycle are all exercised. It caught
nothing in the worker on its first green run, and it demonstrably catches the
one severe bug this project has had — reintroduce it and ten checks fail.

What remains genuinely unproven is everything the fakes stand in for: WASM init
inside a real service worker, content-script injection, real IndexedDB, and
Chrome's own lifecycle. Treat the first real load as a debugging session, not a
demo — just a shorter one than before.

## Related

ADR-0002 (surfaces hold no logic), ADR-0005 (op schema), ADR-0006 (word counts),
ADR-0009 (both surfaces designed first), ADR-0013 (the workings surface),
ADR-0018 (the archive).
Upstream: `crates/wasm`, `crates/core`.
