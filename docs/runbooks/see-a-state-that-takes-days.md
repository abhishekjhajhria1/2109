# See a screen that takes days to reach

**When:** you changed something that only appears after a *history* — the
diagnosis, a fitted curve, a kept-promise distribution, a cooling concept — and
you want to look at it on a real device rather than assert about it in a test.

**Time:** about two minutes.

**You need:** the emulator running (`run-on-android.md`), and a **debug** build
installed. `run-as` works on debuggable packages only; on a release build every
command here fails with `package not debuggable`.

## Why this exists

Some states cannot be reached by tapping. Failing a card schedules it a day out,
so the four lapses the diagnosis needs are four days — there is no sequence of
taps that gets there in one sitting, and before this the screen could only ever
be asserted about. This project's own runbook says that is not the same thing:
**none of the three harnesses catches a dead tap.**

The seeder builds the history with the real core, against the real shipped
content, through the same `Session` and the same `FileLog` the app uses. Every
op in it is one the app itself would have written. It is a fast-forward, not a
fake.

## Steps

1. **Write the log.** From the repository root, because it reads `content/`:

   ```bash
   cargo run -p brain-store --example seed_a_log -- seeded.jsonl
   ```

   It prints what it made and **asserts the state is in there before writing** —
   so if the content ever moves out from under it, you get a failed assertion
   rather than a fixture that quietly does not contain the thing you wanted:

   ```
   24 ops -> seeded.jsonl
   failed card: gq-fac-01 on quant/arithmetic/factors-multiples
   6 other concepts learned, so the map has arrived
   diagnosis: [{"verdict":"missing_foundation","missing":["quant/arithmetic/integers"], ...}]
   ```

2. **Put it where the app reads.** Two hops, because `adb push` cannot write
   into another app's private directory and `run-as` cannot read your machine:

   ```bash
   adb shell am force-stop com.constellation.constellation
   adb push seeded.jsonl /data/local/tmp/seeded.jsonl
   adb shell "run-as com.constellation.constellation \
     sh -c 'cat /data/local/tmp/seeded.jsonl > files/ops.jsonl'"
   ```

   **On Git Bash, prefix each `adb` call with `MSYS_NO_PATHCONV=1`.** Otherwise
   it rewrites `/data/local/tmp/...` into `C:/Program Files/Git/data/...` and
   the push fails with `secure_mkdirs() failed`.

3. **Launch it.**

   ```bash
   adb shell monkey -p com.constellation.constellation \
     -c android.intent.category.LAUNCHER 1
   ```

## Verify

Today should lead with the census, then **"You keep missing Factors and
multiples."** with *Integers* under it. Tapping that row opens the Atlas with
Integers in the middle, its chain traced, and *Factors and multiples · Cooling*
in its **opens up** list — the same fact from the other end.

## On the iOS Simulator, where there is no `run-as`

A simulator keeps its containers as ordinary directories your user owns, so the
two-hop dance above collapses into one `cp` — and this is the *only* way to
reach a later screen there, because nothing can tap a Simulator
(see `run-on-ios.md` §3).

```bash
DEV=<udid>
C=$(xcrun simctl get_app_container $DEV com.constellation.constellation data)

xcrun simctl terminate $DEV com.constellation.constellation
cp seeded.jsonl "$C/Library/Application Support/ops.jsonl"
xcrun simctl launch $DEV com.constellation.constellation
```

**The log is at `Library/Application Support/ops.jsonl`, not `Documents/`** -
`path_provider`'s `getApplicationSupportDirectory()` is what `FileLog` uses, and
`Documents/` on a fresh install is empty, which makes it look like the app has
never written anything.

Terminate **before** copying. A running app holds its own view of the log and
will write over yours on the way out.

## To get back to a clean install

```bash
adb shell pm clear com.constellation.constellation          # Android
xcrun simctl uninstall <udid> com.constellation.constellation   # iOS
```

That drops the log and the settings, and the next launch is day one — which is
worth looking at too, and is the screen every reader sees.

## Changing what it seeds

`crates/store/examples/seed_a_log.rs` is about a hundred lines and reads
top-to-bottom: choose an exam, find a due card that stands on something, fail it
four times, learn six other things well, assert, write. Which card gets failed is
**discovered from the graph**, not named — the content moves, and a seeder that
silently stops producing the state it exists to produce is worse than one that
fails loudly.
