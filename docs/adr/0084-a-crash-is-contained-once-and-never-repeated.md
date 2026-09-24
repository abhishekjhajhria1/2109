# ADR-0084: A crash is contained once, and never repeated

- **Status:** Accepted — not built
- **Date:** 2026-09-23
- **Deciders:** the owner, after a review of what stands between the app and a
  store release
- **Builds on:** [ADR-0062](0062-nothing-reachable-from-a-boundary-may-panic.md)
  (the panic audit, kept by a lint),
  [ADR-0080](0080-catching-what-is-made-elsewhere-on-the-phone.md) (whose first
  real run is the incident below)

## Context

Three facts, each already written down somewhere, that together describe how
this app dies on a phone.

**1. A panic in the core ends the process.** The workspace's release profile
sets `panic = "abort"` to keep the WASM bundle small. `crates/ffi` wraps every
export in `catch_unwind`, and its own header says that net **holds in debug and
test and nowhere else**. An aborting panic cannot be caught. ADR-0062 made
panics rare and lint-enforced. It could not make them impossible, and it says
the remaining answer is "`panic = "unwind"` or a crash reporter, and the second
decides the first".

**2. A crash can repeat forever, because the log remembers why it happened.**
On 21 Sep 2026 the first real-phone run with screenshot catching on died about a
second after launch, every launch. `Noticing` threw on the main thread. The
grant that started it is an op, and `_matchWatchers` restarts every granted
watcher on each reread, so each launch started the thing that killed the last
one. *"The append-only log turned a crash into a brick."* The bug was fixed. The
**shape** is still there for anything a grant starts: the microphone service,
the clipboard read, the browser listener, and whatever comes next.

**3. The platform code catches less than it looks like it does.** Most channel
handlers in `app/android/.../*.kt` catch `Exception`. `UnsatisfiedLinkError`,
`OutOfMemoryError` and `ExceptionInInitializerError` are `Error`s and pass
straight through. ADR-0075 already met one: a 32-bit phone reaching Whisper,
where *"the handler beside it did not catch it"*.

**There is no crash reporting** (DECISIONS, OPEN), so each of these reaches the
owner as a one-star review, if at all. And Google Play counts it: above a
**user-perceived crash rate of 1.09%** (ANRs 0.47%) the app is shown to fewer
people.

What was considered and did not matter: the size cost of unwinding. Unwind
tables make a native library larger, typically by a tenth or so. Against a
28.9 MB arm64 APK that is noise. Against the WASM bundle it is not, and that
is why the WASM build keeps `abort` (below).

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep `abort`, rely on ADR-0062's lint | Nothing to do; smallest library | A panic the lint missed (arithmetic overflow in a dependency, an index in `std`) is still a dead app, with nothing on screen and nothing reported |
| `panic = "unwind"` for the whole workspace | One profile | Grows the WASM bundle that `abort` was chosen to keep small, for a surface where a panic already only kills a service worker Chrome restarts |
| **A `mobile` profile that unwinds; WASM keeps `abort`** (chosen) | The existing `catch_unwind` starts working on phones with no code change at the exports | Two release profiles, and every build command for Android and iOS must name the right one |
| A crash-reporting SDK first (Crashlytics, Sentry) | Stack traces from real phones | Sends data off the phone without an op saying the reader agreed, which rule 4's spirit and the consent-as-op model forbid. Japan's 2023 external-transmission rule requires disclosure of such an SDK in any case. A separate decision, not a substitute for containment |
| A watchdog process | Survives anything | Far more machinery than the failure warrants; not how either platform wants apps built |

## Decision

Four parts. Each stops a different way of dying, and none relies on the others.

### 1. Phones unwind; the browser still aborts

```toml
[profile.mobile]
inherits = "release"
panic = "unwind"
```

`libbrain.so` (both ABIs) and the iOS static archives are built with
`--profile mobile`. `brain_bg.wasm` keeps `release`, `abort` and its size.
`docs/runbooks/build-for-mobile.md`, `run-on-ios.md` and
`tools/core-freshness.cjs` learn the new output path
(`target/<triple>/mobile/`) in the same change, because a build command that
still says `--release` would silently ship `abort` again and every check would
stay green.

### 2. A caught panic poisons the handle, and the log decides what is true

`catch_unwind` needs `AssertUnwindSafe`, which is an honest admission: a panic
halfway through `Session::record` can leave the projections folded over half an
op. So a caught panic **marks the `Brain` poisoned**. Every later call on that
handle returns an error without running, and the surface must `brain_open` a new
one. Reopening replays the log from disk, which is the one thing that was
never at risk (rule 2: derived state is never authoritative).

If the op that caused the panic was committed, **the replay will hit it again
and `brain_open` will fail.** That is the correct outcome. It is caught as an
error, not a crash, and it leads to part 4.

### 3. Two early deaths in a row start the app safely

A tiny file beside the log, `launch.json`, counts launches that did not survive.

- Written at the very start of a launch: `pending += 1`.
- Reset to zero about ten seconds after the first frame. A launch that got
  that far is not the crash this is guarding against.
- If a launch begins with `pending >= 2`, **the app starts safe**: nothing a
  grant would normally start is started. No watcher, no listener, no clipboard
  read, no recording service. Today says so in one line, *11x closed
  unexpectedly twice. Things that run in the background are off for now.*, with one
  tap to turn them back on.

Safe start **writes no op**. It does not withdraw a consent the reader gave. It
declines to act on it for one launch, which is a decision about this process,
not about the person. The 21 Sep brick would have cost two launches instead of
every launch.

### 4. The native boundary catches everything, and a core that cannot open says so

- Every `MethodChannel` handler and every service entry point in Kotlin catches
  `Throwable`, reports it through `result.error` (or stops the service), and
  never lets it reach the looper. Every `System.loadLibrary` and every model
  load does the same.
- Swift channel code has no `try!`, no `as!`, and no force-unwrap on anything
  that came from outside the process. The sweep gets a grep that fails on the
  first two in `app/ios/Runner/*.swift`.
- When `Brain.open` fails, the app draws **one screen**: what happened, that the
  log on the phone is intact, and a button that **exports the raw log** through
  the existing archive path. Never a grey screen, and never a retry loop.

### 5. Seeing crashes, before any SDK

Until there is a decision about a reporter, the app uses what both stores give
with no code in the app: **Play Console's Android vitals** and **Xcode's
Organizer**, both limited to readers who allowed diagnostics at the OS level.
Any SDK that sends a crash off the phone needs its own ADR and, in this
project's model, its own consent op.

## Consequences

**Easy:** the most common way a Rust app dies on a phone becomes an error the
screen can show. A grant that starts something broken costs two launches, not
the app. A reader whose log is somehow unreadable can still get their data out,
which is the promise ADR-0018 made about the archive.

**Hard:**

- Two release profiles. The build must name the right one for each surface,
  and `core-freshness.cjs` must check the path it actually produced.
- `panic = "unwind"` only helps where the stack unwinds *through Rust*. A panic
  in a `Drop` during unwinding still aborts. That is fine: those are bugs ADR-0062's
  lint exists to prevent.
- Safe start adds a state every screen that draws a background feature must
  respect. It must be tested by faking two early deaths, because nobody will
  meet it by accident on an emulator.

**What it forecloses:** relying on the lint alone as the only thing standing
between a panic and a dead app. And any silent crash reporting.

## Revisit when

- A crash reporter is chosen. Its ADR decides whether part 5 is replaced and how
  consent for it is recorded.
- Android vitals or Organizer show a crash cluster that part 3 did not contain.
  Then the ten-second window, or what counts as "started by a grant", is wrong.
- The WASM bundle's size stops mattering (e.g. it is served rather than
  packaged). Then one unwinding profile for everything is simpler than two.
