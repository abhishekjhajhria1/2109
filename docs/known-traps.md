# Known traps

Things in this codebase that **look like bugs and are deliberate**.

Developers and AI agents "fix" these constantly. Every entry costs someone an
afternoon before it gets reverted. If you are about to correct something that
looks obviously wrong, check here first.

## Some of these describe the app that was deleted, not the one that is here

The Flutter app was deleted on 2 Sep 2026 and **rebuilt from nothing on 2-3 Sep
2026**. Its Flutter, Dart, Android, iOS, NDK, Gradle and emulator entries were
kept through the deletion deliberately: each one cost somebody an afternoon,
none is discoverable from an empty directory, and the rebuild was going to meet
them all again.

It did. `keep.c` throwing away every export, `lipo` refusing a device and a
simulator slice, the two status-bar flags named after opposite things, a
`double` where Dart wanted an `int` - all still true of the app in `app/`.

**Some entries name code the rebuild wrote differently, and a `See:` line can
then point at a symbol that does not exist.** Six were found and corrected on
3 Sep 2026 - `screens_test.dart` (twice), `loadDesignFonts`, `readInt`/
`readReal` in the wrong file, `_Grades._widestWord`, and a `_seed` helper the
new camera does not have. Treat a `See:` that does not resolve as a sign the
entry predates the rebuild: the *trap* is still real, the *citation* is stale.
Fix the citation rather than doubting the entry, and assume there are more -
this list was written by grepping, not by reading every line.

The deleted code is in `../../constellation-surfaces-removed-2026-09-02.zip`.

## How to add an entry

When you catch yourself thinking "why on earth is it done this way" and the
answer turns out to be good, add it. Format:

```
### <the thing that looks wrong>
**Looks like:** what a reader assumes is broken.
**Actually:** why it is correct.
**If you change it:** what breaks.
**See:** ADR / issue / commit.
```

---

## Entries

### `OpKind::category()` has no wildcard arm and looks like an oversight
**Looks like:** a match begging for `_ => Category::Other`.
**Actually:** the missing wildcard is the entire point. It makes adding an
`OpKind` variant a compile error until someone decides where it belongs, which
is the only mechanism stopping a new op from being silently ignored by every
projection.
**If you change it:** new features quietly do nothing and nobody finds out for
weeks.
**See:** ADR-0007.

### `Projections::apply` is a hand-written list of calls, not a loop
**Looks like:** boilerplate that wants a `Vec<Box<dyn Projection>>`.
**Actually:** the set is known at compile time. Dynamic dispatch would cost a
virtual call per op per projection and buy nothing, since nothing registers
projections at runtime.
**If you change it:** slower replay, and the compiler stops checking that every
projection is wired.
**See:** ADR-0007.

### Migrations patch untyped JSON instead of typed values
**Looks like:** throwing away type safety exactly where it matters most.
**Actually:** a migration operates on ops written by a build that no longer
exists. Typed migrations mean keeping every historical `OpKind` compiled in
forever. The typed decode happens once, after every step has run, so a wrong
chain fails loudly rather than dropping fields.
**If you change it:** the type system grows without bound and old shapes have to
keep deriving traits they no longer need.
**See:** ADR-0007, `crates/core/src/migrate.rs`.

### `Session` holds a graph and syllabus that never came from the op log
**Looks like:** state smuggled in outside the one source of truth.
**Actually:** the concept DAG and syllabi are authored *content*, shipped with
the app, identical for every user. Putting content in a personal op log would
duplicate the whole syllabus per user and make a correction unshippable.
**If you change it:** every syllabus fix becomes a migration.
**See:** ADR-0003.

### Ops are never updated or deleted, even for obvious mistakes
**Looks like:** missing `UPDATE` / `DELETE` paths; corrections written as new
rows; the log full of superseded entries.
**Actually:** the log is append-only by design. Corrections are new Ops that
supersede old ones. Sync, undo, and every learning analytic depend on this.
**If you change it:** sync silently breaks, history is destroyed, and mastery
scores become unreproducible.
**See:** ADR-0001.

### Projections can be deleted entirely and it is not data loss
**Looks like:** a destructive operation with no confirmation and no backup.
**Actually:** projections are derived. Dropping and rebuilding them from the op
log is the *intended* repair procedure for a corrupt index.
**If you change it:** you will add ceremony around something that should stay
cheap, and people will stop rebuilding when they should.
**See:** ADR-0001, `runbooks/rebuild-projections.md`.

### A Concept and a Syllabus Node look almost identical
**Looks like:** duplicated structures begging to be merged.
**Actually:** a Concept is global and exam-agnostic; a Syllabus Node is one
exam's overlay onto it (scope, weight, format). Merging them means duplicating
all content per exam.
**If you change it:** GMAT/GRE/CAT content triplicates and every correction has
to be applied three times.
**See:** ADR-0003, `glossary.md`.

### Logic that "obviously belongs" in the UI lives in the Rust core
**Looks like:** an awkward FFI round trip for something trivial, e.g. deciding
whether a card is due.
**Actually:** three surfaces consume that logic and must agree exactly. A
scheduling rule reimplemented in Dart diverges invisibly.
**If you change it:** the extension and the app disagree about a user's review
queue, and nobody notices for weeks.
**See:** ADR-0002.

### FSRS treats anything under 24 hours as "same day", not just zero
**Looks like:** an off-by-one. Anki's rule is `delta_t == 0`; ours is
`elapsed < 1.0`.
**Actually:** Anki counts whole days against a user-configured day-cutoff. We
have no cutoff - the op log stores real timestamps - so "less than 24 hours
since the last review" is the closest honest equivalent. Using `== 0.0` would
send almost every same-sitting review down the long-term path, where elapsed
time is near zero, the spacing term collapses and stability comes out unchanged.
**If you change it:** relearning a card you just failed silently stops teaching
the model anything.
**See:** ADR-0008, `fsrs::SAME_DAY_DAYS`.

### `initial_difficulty` is not clamped, and its caller depends on that
**Looks like:** a missing `.clamp(1.0, 10.0)`, especially since every other
difficulty value in the module is clamped.
**Actually:** mean reversion pulls difficulty towards the raw `D0(Easy)`, and
with the fitted FSRS-6 defaults that value is about **-4.8**. Clamping it to 1.0
first weakens the reversion on every single review. The reference clamps at the
call sites, and so do we.
**If you change it:** nothing fails, no test that checks ranges notices, and
every difficulty in the system drifts.
**See:** ADR-0008.

### The FSRS reference vectors do not all use the default weights
**Looks like:** `fsrs::tests::reference_vectors` runs some cases against a
hardcoded array instead of `Params::default()`, which reads like a copy-paste
slip.
**Actually:** `fsrs-rs`'s `test_next_states` and `test_memo_state` build their
scheduler from a **test-local `PARAMETERS`** constant - a 19-weight FSRS-5 set -
not from `DEFAULT_PARAMETERS`. Checking our FSRS-6 defaults against those
numbers fails, and looks exactly like a transcription bug in our own code. It is
not. The vectors are kept against the weights that produced them, extended to 21
the way `check_and_fill_parameters` does: `w[19] = 0`, `w[20] = 0.5`.
**If you change it:** you will spend an afternoon hunting a bug in correct code.
**See:** ADR-0008.

### The WASM bundle is deliberately *not* web-accessible
**Looks like:** an omission - the extension's own code lives in
`vendor/brain/`, so surely it needs listing in `web_accessible_resources`.
**Actually:** `background.js` reaches it by relative `import`, as one extension
page importing another. Nothing in a web page ever loads it. Listing it lets
**any site on the internet** detect that this extension is installed, for no
benefit. It was listed once, and `src/lib/extract.js` - which genuinely is
imported from a content script and so genuinely does need listing - was not, so
saving was broken on every page.
**If you change it:** either you add a fingerprinting surface, or you break
capture. `extension/test/wiring.cjs` fails in both directions.
**See:** `extension/test/wiring.cjs`.

### `chrome.tabs` does not need the `tabs` permission
**Looks like:** six `chrome.tabs.*` calls and no `"tabs"` in the manifest.
**Actually:** `create` needs no permission; `sendMessage` needs a host
permission for the target tab, not this one; `query` works either way and
populates `url` and `title` for any tab we hold a host permission over, which
`<all_urls>` covers. Adding `"tabs"` would widen the install prompt and buy
nothing.
**If you change it:** users see a scarier permission prompt for no capability.
**See:** `extension/test/wiring.cjs`, which encodes this so nobody "fixes" it.

### Temperature right after a review is the same for every grade
**Looks like:** a review screen can show, under each grade button, the state the
concept lands in - so failing a card visibly cools its star.
**Actually:** `Temperature::Cooling` is `recall < 0.9`, and `recall` is
`retrievability(elapsed, stability)`. At the instant of review elapsed is zero,
so retrievability is 1.0 whatever grade was given. All four buttons show the
same thing. Worse, `reps` increments on a lapse too, so a failure can tip a
concept past `MASTERY_REPS` and *promote* it. What actually differs across
grades is stability - which is what `interval` already expresses, in the unit a
student thinks in.
**If you change it:** you ship four identical pips, or one that rewards failure.
**See:** ADR-0010, `Knowledge::prepare`.

### `Params::interval` never returns less than a day
**Looks like:** a bug, because Anki brings a failed card back in ten minutes.
**Actually:** deliberate. This crate has no learning steps, and `interval`
clamps to `1.0`. A failed card returning within the session is the review
queue re-inserting it - surface policy, not a schedule. Do not invent a
sub-day interval here to make a button read nicely; that would put a number in
the model the model never produced.
**See:** `Scheduled`, ADR-0010.

### `getElementById` returns null for a typo, and null waits
**Looks like:** a pane that renders blank, or a click that does nothing, with a
`TypeError` three calls away from the actual mistake and naming neither the id
nor the file.
**Actually:** `$("q-promt")` returns `null` happily. The failure surfaces
wherever something first touches the result.
**If you change it:** nothing, as long as `wiring.cjs` still cross-checks every
`$("...")` in `popup.js` against every `id=` in `popup.html`, and every
`ask("...")` against the worker's handler table. Both were proven to fail when
deliberately broken.
**See:** `extension/test/wiring.cjs`.

### A `Seen` principle is still listed as a gap on a workings page
**Looks like:** an off-by-one in `Lit::is_a_gap` - the reader has clearly met
this concept, so why is the page still telling them to go and learn it?
**Actually:** `Seen` is exposure without effort, and `Cooling` is measurably
slipping. Neither is something an explanation can safely stand on, so both count
as gaps, exactly as they do in `Knowledge::missing_prerequisites`. The two are
asserted equal on purpose: if a workings page and the review diagnosis disagreed
about the same hole, one of them would be lying to the user.
**If you change it:** the explainer starts claiming a foundation the reader does
not have, and the "you are not failing Bayes, you never learned conditional
probability" diagnosis contradicts the page that just said Bayes was fine.
**See:** ADR-0013 section 3, and `Lit::recognition`, which answers the *other*
question - how recognisable something is - and deliberately ranks `Cooling`
second while `is_a_gap` counts it as missing.

### The fit is a grid search, in a codebase that could obviously do calculus
**Looks like:** a lazy optimiser. One parameter, brute-forced over 128 points,
when gradient descent would be faster and more precise.
**Actually:** a gradient optimiser stops on a convergence test, and a convergence
test is shaped by how much time it was given. Two devices of different speeds
would then produce **different schedules from the same log**, which breaks I-4
and I-9 and surfaces only as a phone and a laptop disagreeing about what is due.
A grid of N points is the same N points everywhere. The budget is in steps and
never in milliseconds for exactly this reason (I-24).
**If you change it:** determinism goes, and the failure is silent and months
later.
**See:** ADR-0017 section 2.

### `refit` returning `Some` twice in a row is not a bug
**Looks like:** the fit failed to converge, or is being run twice by mistake.
**Actually:** it is iterative by nature. Rebuilding recomputes every stability
against the new curve, which changes the observations the next fit sees, which
can move the curve again. It settles in a handful of rounds - the test asserts
fewer than ten. One round gets most of the benefit, and a caller on a phone
should do one round per opportunity rather than looping, because each round is a
full replay.
**See:** `Session::refit`, and `a_refit_rebuilds_the_schedule_against_the_fitted_curve`.

### `interval()` at 90% retention is the same for every curve shape
**Looks like:** the fitted curve is not being applied - flat and steep memories
get identical intervals.
**Actually:** stability is *defined* as the days until recall falls to 90%, and
`factor()` exists to keep `R = 0.9` exactly at `elapsed == stability` for every
value of decay. So at the default retention the interval is the stability,
whatever the shape. The shape shows up at every *other* retention.
**If you change it:** you will "fix" `factor()` and break the definition of
stability. A test written at 0.9 compares two identical numbers and passes
forever no matter how broken the fit is - `fitting_changes_the_intervals_a_user_actually_gets`
measures at 0.8 for this reason.
**See:** ADR-0017, and I-25.

### `Rapport` looks like a drip-feed and there is no way to skip it
**Looks like:** artificial pacing. The good observations are locked behind
weeks of use, and a power user who wants everything now cannot have it - in a
codebase whose design principle is "power users get one switch to enable
everything".
**Actually:** it is not a feature gate, it is an evidence gate. A notice above
`Rapport::New` is one whose evidence *does not exist yet* for that person -
nobody has a best hour after four reviews. Unlocking it early would not reveal
a hidden feature, it would print a confident sentence containing a number that
means nothing. I-23 asserts exactly this, by running every gated cue against a
nearly-empty log and requiring silence.
**If you change it:** the companion starts telling new users things about
themselves that are statistically indistinguishable from noise, in a voice that
sounds certain. That is the single fastest way to lose the trust this whole tier
runs on.
**See:** ADR-0016 section 1.

### Rapport counts days shown up, not days since install
**Looks like:** an obvious bug - the user installed this four months ago and the
app still calls them new.
**Actually:** they opened it twice. Elapsed time is not acquaintance, and a
median gap computed from two visits four months apart describes nobody. Counting
attendance is what makes every downstream pattern honest.
**See:** `Companion::rapport`, and ADR-0016 section 1.

### Nothing records which suggestions were *offered*, only which were taken
**Looks like:** a missing denominator. You cannot compute a take-rate from this.
**Actually:** deliberate. Recording every offer would write a line to the
append-only log every single time the popup opened, which is a large permanent
cost for a tidier statistic in one sentence. `NeverTakesThese` gets what it needs
from "plenty taken, never this kind, and several waiting", which is enough to be
true.
**If you change it:** the log gains a high-frequency write driven by UI
rendering rather than by user action, which is the opposite of what rule 4 and
ADR-0005 are for.
**See:** ADR-0016 section 3.

### The companion writes its own sentences instead of asking a model
**Looks like:** hard-coded copy in `companion.rs`, three variants each, in a
codebase that has an ADR about using a hosted LLM. Surely the model should write
these.
**Actually:** the sentence being in Rust is what makes the app articulate with
no network, on a spent free tier, and on day one before any prompt exists. The
model's job is to *rewrite* a line that already works, never to produce one.
Delete the copy and the free-tier promise in `DECISIONS.md` breaks — the app
stops being able to speak rather than merely sounding flatter.
**If you change it:** every notice becomes a network round trip, an outage makes
the companion mute, and the model becomes the source of claims about the user,
which is the exact failure ADR-0015 exists to prevent.
**See:** ADR-0015 sections 1 and 2, and I-22.

### `Notice::say` is recorded on being shown, not on being clicked
**Looks like:** a lost signal - we never learn whether anyone read it.
**Actually:** a rule that only counted clicks would repeat the same line forever
at anyone who reads notifications and swipes them away, which is most people.
The claim being recorded is "this was put in front of them", and it was.
**If you change it:** the companion becomes a nag to exactly the users who are
paying attention.
**See:** ADR-0015 section 3.

### The companion holds a `notifications` permission and usually says nothing
**Looks like:** a broken feature. Days pass with no notification.
**Actually:** silence is the common case and it is correct. It speaks at most
once a day, only inside a routine the user set, and only when a cue actually
fires. With no routine set it never speaks first at all, which is the default. A
companion that finds something to say every day is one that is making things up.
**If you change it:** you have built a nag, and nags get uninstalled during the
week they would have been most useful.
**See:** ADR-0015 section 8.

### A widening migration step does nothing at all
**Looks like:** dead code. `Change::Widens` steps run `nothing` over every op
and the version still moves, so the whole step could be deleted.
**Actually:** the bump is the point. Adding an enum variant leaves every stored
op valid while making *new* ops unreadable to an older build, and the version
number is the only thing that makes a stale client refuse the sync instead of
silently dropping ops it cannot parse. The step is where the reason is written
down, and `plan()` prints it.
**If you change it:** two builds both claim the same schema version, one of them
cannot read the other's ops, and the guard that exists for exactly this case
never fires.
**See:** ADR-0014.

### The pinned GNU toolchain cannot build `windows-sys` 0.53 or newer
**Looks like:** `error calling dlltool 'dlltool.exe': program not found`, then
after putting the toolchain's own `self-contained` directory on PATH,
`dlltool.exe: CreateProcess`.

**Actually:** it is a *version boundary*, not the crate. Measured, not guessed:

| | Result |
|---|---|
| `windows-sys` 0.52 (via `windows-targets` 0.52.6) | **builds** - ships prebuilt `.a` import libraries |
| `windows-sys` 0.61 (via `windows-link` 0.2) | **fails** - generates import libraries with `raw-dylib` |

`raw-dylib` needs `dlltool`, and `dlltool` shells out to the GNU assembler.
The toolchain ships `dlltool.exe` under
`lib/rustlib/x86_64-pc-windows-gnu/bin/self-contained/` but **no `as.exe`
anywhere**, and neither is on PATH - which is the whole failure.

Today's `tokio` resolves `mio` -> `windows-sys` 0.61, so tokio does not build,
and neither does anything on top of it: **no mio, no axum, no reqwest**. Say it
that way round. "The toolchain cannot build `windows-sys`" is false and will
send someone down the wrong road.

**If you change it:** the cheap fix is probably a MinGW-w64 binutils install
(~100 MB, supplies `as.exe`) rather than the ~3-7 GB of Visual Studio the
toolchain pin exists to avoid - *probably*, because nobody has tried it here.
Pinning `windows-sys` down to 0.52 is not a road: `mio` requires `^0.61`, so
you would be pinning a transitive dependency against its own manifest.
`brain-server` sidestepped all of it and stays on `std::net` via `tiny_http`;
ADR-0011 section 5 has the reasoning.

**Reproduce it in a minute**, before believing any of the above:
```bash
cargo new /tmp/t && cd /tmp/t
cargo add tokio --features net,rt-multi-thread && cargo build   # fails
cargo remove tokio && cargo add windows-sys@=0.52.0 --features Win32_Foundation
cargo build                                                     # succeeds
```
**See:** `rust-toolchain.toml`, `crates/server/Cargo.toml`.

---

### Saved page text is attacker-controlled, and one day it will be a prompt

Nothing in the extension makes a network call today, so this is currently
inert. It stops being inert the moment ADR-0004 lands: summarise, tag,
extract-concepts and explain-deeper all take **text lifted off a web page** and
put it in front of a model. A page can carry instructions written for that
model rather than for the reader - white text, a comment, an alt attribute -
and `extract.js` is a density heuristic that will happily keep them.

The consequence is not "the model says something silly". It is that a saved
page could steer a call made **on the user's behalf, with the user's key and
the user's syllabus context in the prompt**.

**If you build the AI route:** captured content is data, never instruction.
Fence it, label it as untrusted in the system prompt, and let the model return
only structured output the core validates - a concept id that must already
exist in the DAG, a grade in 1..4 - never free text that becomes an op. The op
log is the thing to protect: a summarise call must not be able to invent an
op, only to propose a value a typed constructor then refuses or accepts.

**See:** ADR-0004, `extension/src/lib/extract.js`, `crates/core/src/op.rs`.

---

### A calibration answers `None` for most readers, most of the time

**Looks like:** an unfinished feature. `session_length()` returns `None`, so
does `leech_threshold()`, and the obvious fix is a sensible default — Anki uses
eight, so use eight.

**Actually:** the silence *is* the answer, and it is the whole design. A
threshold derived from nine reviews is noise wearing the word *personal*, and
the harm is not symmetric: `leech_threshold` is a licence to take somebody's
card away. Two of its tests assert the absence of a finding rather than a
finding — a reader who never degrades has no session length, and a reader who
eventually cracks every card never loses one. Filling in a default would turn
both of those into the failure they were written to prevent.

**If you change it:** every reader gets a personalised-looking number that is
about nobody, sessions end for people who were doing fine, and cards get
suspended from readers who were about to get them.

**See:** ADR-0029, I-29, `crates/core/src/projection/calibrate.rs`.

---

### `difficulty_prior` is computed and nothing reads it

**Looks like:** dead code, or a wiring step somebody forgot.

**Actually:** consuming it means feeding it into `Params::initial_state`, which
changes the schedule of **every new card in the product**. ADR-0029 says that
needs a measurement showing it beats the population `D0` on a real log, and
there are no real logs yet. Shipping it because it is written is how a
scheduling regression arrives with nobody able to say when.

**If you change it:** every new card's first interval moves, and the only
evidence that it moved in the right direction is that the code looked sensible.

**See:** ADR-0029 §"Not wired yet".

---

### `Untrusted` has no `Display`, and that is not an oversight

**Looks like:** a missing impl. It wraps a `String`, every other newtype in this
codebase can be printed, and `format!("{material}")` failing to compile is
annoying.

**Actually:** that compile error is the entire defence. Captured page text is
attacker-controlled — white text, a comment, an alt attribute, written for the
model rather than for the reader — and a `String` field is one careless
`format!` away from being an instruction in a prompt built with the user's key
and the user's syllabus context. The careless `format!` is invisible in review
because it looks exactly like every other one. `fenced()` is the only way out,
and it labels what it is emitting.

**If you change it:** prompt injection stops needing a mistake and starts
needing only a hurry.

**See:** ADR-0030, I-32, `crates/core/src/brief.rs`.

---

### `Proposed::into_op` returns an `OpKind` and not an `Op`

**Looks like:** an inconvenience. The caller has to go through
`Session::record` anyway, so why not hand back the finished thing.

**Actually:** because then there would be two ways for a model response to reach
the log, and one of them would skip the place that mints sequence numbers. The
`Confirmed` argument is the same idea in the other direction — a type rather
than a `bool`, so "the user said yes" cannot be defaulted, inverted or passed by
accident.

**If you change it:** a model response can become a log entry without a person
in between, and the op log is the one thing in this system that cannot be
repaired.

**See:** ADR-0030, I-31.

---

### `AiCallMade` is read by a projection and still written by nothing

**Half of this trap closed on 1 Sep 2026** and the remaining half is the more
confusing one, so it is worth restating rather than deleting.

`projection::meter::Meter` now folds the op into calls and tokens per purpose
over a rolling month, and `Session::may_call` answers whether another call fits
an allowance. So metering exists and has tests.

**Nothing writes one.** No client has ever made a network call, so the meter
folds an op that never arrives and every reader is inside every allowance
for ever. `Meter::record` is the constructor a caller should use when that
changes; it lives next to the reader precisely because a surface that forgot to
write one would meter nothing and nothing would fail, which is the quietest
kind of bug this system can have.

The trap is now the opposite of what it was: reading `meter.rs`, seeing tests
pass, and concluding a tier is *enforced*. It is not, and it will not be here —
the log is client-writable, so the allowance is an argument and the server is
the enforcement point (ADR-0022, ADR-0030).

**See:** ADR-0030, ADR-0004, `crates/core/src/projection/meter.rs`.

---

### `MemoryLog` has two ways in, and only one of them is writing

`append` takes a `PendingOp` and mints the next position. `reinstate` takes a
committed `Op` and puts it back at the position it already has. A second way
into an append-only log looks exactly like the mutation path the `OpLog` trait
was shaped to prevent, and it is not one: an op already present is returned as
`None` and left completely untouched, so no argument you can pass changes a
stored op.

The distinction is load-bearing rather than stylistic. Rehydration must keep
positions or the log restarts at 1 on every process start; writing must mint
them or two ops collide. Using the wrong one is the bug below.

`reinstate` is on `MemoryLog` and deliberately **not** on `OpLog`. Bringing
yourself back up is something an implementation does to itself, not part of a
protocol every implementation owes its callers.

**See:** `crates/core/src/log.rs`, I-26, ADR-0018.

---

### A projection replay that leaves the log empty passes every test

For a while `Session::load_stored` folded stored ops into the projections and
never put them back in the log. Every projection answered correctly. Every
query was right. Two hundred and fifty three tests passed.

It was still losing data on every service-worker wake. The log came back up
empty, so `head` was `ORIGIN`, so the next `record` handed out sequence 1 - and
IndexedDB keys its object store by `seq`, so `put` wrote the new op **over the
oldest one**. Chrome kills the worker after about thirty idle seconds, so this
ran constantly.

What made it invisible: every test drove **one** session from empty, and the
real system never does that. The bug lived in the seam between two correct
components, in the composition only the worker performs.

**If you add a projection or a load path:** the question to ask is not "is this
component right" but "what does the surface actually call, in what order,
across a restart". `a_reloaded_session_keeps_counting_where_the_stored_log_
stopped` is that question written down.

**See:** `crates/core/src/session.rs`, I-26, ADR-0018.

---

### Import gives ops new positions and that is not data loss

An imported op keeps its id and its timestamp and gets a **new** sequence
number. Diffing an archive against the log it came from will therefore show
every `seq` changed, which looks alarming and is correct.

Positions are local bookkeeping. The server assigns its own on sync, and two
devices merging would collide on them immediately. Op ids are the identity;
sequence numbers are only an order. This is the case I-13 already covers, and
it is what lets restore, cross-device merge and re-importing the same file all
be the same code path.

**See:** `crates/core/src/archive.rs`, ADR-0018 section 3.

---

### A fake that is wrong in the direction of passing

`worker.cjs` stands in a fake IndexedDB and a fake `chrome` in front of the
real service worker. Both were wrong on their first run, and both were wrong
in the worst possible way: they made things look fine.

**The transaction fired `oncomplete` before its requests fired `onsuccess`.**
`db.js` reads a result inside `onsuccess` and resolves its promise from
`oncomplete`, so a store holding four ops read back as zero. The harness
reported four ops in memory and none on disk, which is exactly what the real
data-loss bug looked like - and the worker was innocent.

**Only `background.js` was cache-busted between generations.** Node keys the
module cache by resolved URL, so `./lib/db.js` resolved identically on every
boot and the same instance came back, cached `open()` promise and all, still
pointing at the previous database. The "fresh install" test was quietly the
old install. Every relative `./lib/*.js` import is now versioned too.

**The rule this leaves behind:** a fake must be verified to fail. Before
trusting `worker.cjs`, the bug it exists to catch was reintroduced and the
harness was watched failing - ten checks, one reporting four stored rows after
five saves. Same discipline as the clippy probe in the build runbook, for the
same reason: a check that has never been seen failing is not known to work.

**See:** `extension/test/worker.cjs`, `docs/runbooks/build-and-test.md`.

---

### `worker.cjs` rewrites two import specifiers and will break if you rename

The worker imports the `--target web` WASM bundle, which uses `fetch` and
`import.meta.url` and cannot load under Node. The harness rewrites that one
specifier to a shim over the nodejs build, and versions the `./lib/*.js`
imports for the reason above.

Both rewrites are **asserted, not assumed**. Rename the vendor path or move
`lib/`, and the harness throws by name telling you to update it - rather than
importing a file with nothing patched and passing every check against a worker
that never loaded the core.

**See:** the `VENDOR` constant and `boot()` in `extension/test/worker.cjs`.

---

### Two build systems, and neither knows the other exists

Cargo builds `libbrain.so`. Gradle packages whatever is sitting in
`app/android/app/src/main/jniLibs/`. **Nothing connects them.** Change the
Rust, skip `node app/tool/build-core.cjs`, and Gradle ships the previous core
with no warning of any kind - the APK builds, installs and runs, on an older
brain.

A Gradle task could invoke cargo. It would also put the Rust toolchain on the
critical path of anyone who only wanted to change a colour, and run cargo on
the ninety-nine builds out of a hundred where nothing Rust changed.

**What catches it instead:** `Brain.expectedSchema` in `lib/core/brain.dart`
is compared against `brain_schema_version()` from the loaded library at
startup, and a mismatch refuses to open. A stale core then fails loudly on
the first screen rather than subtly on the tenth. That check is the only
thing standing between a forgotten command and a quietly wrong schedule.

**See:** `app/tool/build-core.cjs`, `app/lib/core/brain.dart`.

---

### The Rust target name is not the Android ABI name

| Rust target | jniLibs directory |
|---|---|
| `aarch64-linux-android` | `arm64-v8a` |
| `armv7-linux-androideabi` | `armeabi-v7a` |
| `x86_64-linux-android` | `x86_64` |

They look close enough to type from memory and they are not. A `.so` in the
wrong directory builds, installs and runs - until the one device that needed
that ABI, which throws `UnsatisfiedLinkError` at first use.

`build-core.cjs` holds the mapping so nobody types it twice. Skip `x86_64` and
the emulator will not run, which is a confusing hour when the phone works.

**See:** `app/tool/build-core.cjs`.

---

### `minSdk` and the NDK linker's API level are the same number twice

`.cargo/config.toml` links against `aarch64-linux-android**24**-clang`, and
`app/android/app/build.gradle.kts` says `minSdk = 24`. Those are the same
decision written in two files that never see each other.

Lower `minSdk` alone and Google Play will happily install the app on Android 6
devices where `libbrain.so` refuses to load. The failure is an
`UnsatisfiedLinkError` **at first use, not at install**, so it reaches a user
before it reaches you.

`ndkVersion` is pinned in the same file for a related reason: leaving it as
`flutter.ndkVersion` means a Flutter upgrade can change the NDK under a
prebuilt `.so`.

**`build-core.cjs` now refuses to build when the two disagree**, naming both
numbers. That is a guard, not a fix - the decision is still written twice.
The iOS script shows what the fix looks like: it reads the deployment target
out of `Runner.xcodeproj`, so there is only ever one number to be wrong.

**See:** `.cargo/config.toml`, `app/android/app/build.gradle.kts`.

---

### `Brain.open` cannot be tested, which is why `Brain.openAt` exists

`Brain.open` calls `getApplicationSupportDirectory()`, a platform channel.
There is no platform under `flutter test`, so any test touching it fails on a
plumbing error rather than on anything real - and the memory rules in `_ask`,
which are the part of this app most likely to be silently wrong, would go
unchecked forever.

`Brain.openAt(path)` is the primitive; `open()` is the convenience that
resolves a directory first. The split is not test scaffolding leaking into
production code - a desktop build wanting an explicit path uses it too - but
the test suite is why it was pulled apart.

**See:** `app/lib/core/brain.dart`, `app/test/core_test.dart`.

---

### iOS throws away every export, because nothing references them

On Android the core is a shared library and its exports survive by definition.
On iOS it is a **static archive**, and a linker pulls a member out of an archive
only when something references a symbol inside it. Dart's lookups happen at
runtime through `DynamicLibrary.process()`, which the linker cannot see.

So with nothing else in play, *no member of `libbrain.a` is linked at all*. The
app builds without a warning, installs, and dies on the first screen looking up
a symbol that was never there.

`app/ios/brain/keep.c` takes the address of all 22 exports. That is the
reference the linker needs. `-force_load` would do the same in one flag, but its
path inside an `.xcframework` moves between CocoaPods versions, and when it
moves the failure is this same silent one. A C file cannot move.

**Add an export and you must add it to `keep.c`.** `cargo test -p brain-ffi`
fails until you do and names the symbol - because forgetting breaks nothing on
Android, nothing in a Mac build, and nothing at all until somebody calls the new
function on a phone.

**See:** `app/ios/brain/keep.c`, `crates/ffi/tests/header.rs`.

---

### `lipo` cannot merge a device and a simulator, and it is right not to

An iPhone and the simulator on an Apple Silicon Mac both run arm64. A fat
archive is indexed by architecture alone, so it has nowhere to put two arm64
slices - and they are genuinely different binaries, built against different SDKs.
`lipo` refuses. That refusal is the entire reason `.xcframework` exists.

So `build-core-ios.cjs` merges only the two *simulator* slices (Apple Silicon
and Intel) and lets `xcodebuild -create-xcframework` hold the device archive
separately. Drop `x86_64-apple-ios` to save a minute and an Intel Mac cannot run
the simulator, which is a confusing afternoon for somebody who is not you.

**See:** `app/tool/build-core-ios.cjs`.

---

### A release APK cannot be inspected, so verify storage with the debug one

`adb shell run-as <package>` is how you read an app's private files, and it
answers `package not debuggable` for a release build. That is Android working
correctly, and it arrives exactly when you are trying to confirm that the op log
on the device is what ADR-0020 promises.

Install the debug APK over the release one - same debug signing key, same
package, so the data directory carries over - and `run-as` works. Reading the
release build's log from the debug build is also a small proof in itself: two
separately compiled binaries, one file, same contents.

The debug APK is about three times the size (151 MB against 46 MB, most of it
`kernel_blob.bin`), which on a used emulator is the difference between
installing and `Requested internal only, but not enough space`.

---

### Wiping an emulator un-authorises adb, and the fix looks unrelated

`emulator -wipe-data` clears `/data/misc/adb/adb_keys` along with everything
else, so the next `adb` call answers `unauthorized` and points at a confirmation
dialog on a device you are driving from a terminal. Restarting the adb server
(`adb kill-server && adb start-server`) re-offers the host key and the emulator
accepts it without anybody tapping anything.

Worth knowing before wiping: on Windows every `adb shell` path also needs
`MSYS_NO_PATHCONV=1`, or Git Bash rewrites `/data` into `C:/Program Files/Git/data`
and `df` reports on a directory that does not exist.

---

### A `double` where Dart expected an `int`, and a grey screen to show for it

JSON has one number type and Dart has two. `serde_json` writes `3` for one Rust
type and `3.0` for another; `jsonDecode` hands back an `int` for the first and a
`double` for the second. Which one arrives depends on the Rust type behind the
field - a detail no screen should have to know, and one that can change without
the schema changing at all.

A bare `as int?` throws on the wrong one. And a throw during `build` in a
**release** Flutter build renders a plain grey rectangle with no message on it:
no red screen, no text, nothing on the device to indicate what happened. The
message goes to logcat only.

`_int`, `_real` and `_str` in `app/lib/core/answers.dart` coerce instead of
casting. Every number a screen reads goes through them.

**See:** `app/lib/core/answers.dart`, the three coercers at the top;
`app/test/review_test.dart`, which builds a screen from a literal core answer.

---

### A widget test's surface is 800x600, and every screen is a lazy list

`ListView` builds only what is visible. A test view defaults to 800x600 - short
and wide, nothing like a phone - so rows that would be perfectly visible on a
390x844 screen are simply never built, and `find.text` answers `findsNothing`.

That reads exactly like a rendering bug and is not one. The Map screen hit it
first: its constellation is a square, so on a 600-tall surface it alone filled
the viewport and every row beneath it went unbuilt.

The rebuilt suite sets the surface explicitly in every harness rather than
relying on a shared helper: `_shoot` in `app/test/shots/shots.dart` and `_open`
in `app/test/review_test.dart` both call
`tester.binding.setSurfaceSize(<phone>)` and register a tear-down that resets
it. Do the same rather than calling `pumpWidget` directly. (The old
`screens_test.dart` and its `show` helper were deleted with the first app.)

**Setting `MediaQuery(size:)` is not the same thing and does not work.** The
viewport is laid out against the render surface; the query only tells widgets
what to *believe* about it. A helper that wrapped screens in a 390x844
`MediaQuery` while leaving the surface at 800x600 passed its whole suite and was
hiding a row that overflowed by 144px at real phone width.

---

### An emoji font can break the one rule the palette has

`↗`, `▶`, `☆` and a dozen other useful glyphs have an **emoji presentation**,
and Android picks it. A row meant to carry a small monochrome mark then shows a
full-colour pictogram - in a design whose single rule is that colour means a
learning temperature and nothing else.

It is not a rendering nit. The blue-and-white arrow that appeared on the
capture screen read as a *state*, which it is not, in the one place a reader is
being asked to judge state by colour.

The old fix appended **U+FE0E**, the text variation selector, to every glyph.
That worked but had to be remembered, and it only ever covered characters that
happen to exist in a font.

**The app no longer draws any glyph as text.** `app/lib/design/glyph.dart`
strokes the same fifteen paths the design book and `extension/src/popup.js`
define, on the same 24-unit grid, through a `CustomPainter`. There is no font in
the path, so there is no emoji presentation to suppress and nothing to remember
per-glyph - and the two surfaces are now drawing provably the same shapes rather
than two icon sets that happen to look similar.

If you need a new mark, add a path to `Glyph`. Do not reach for a character.

**See:** `app/lib/design/glyph.dart`.

---

### `canLaunchUrl` answers false on Android 11 and true on Android 10

Since Android 11 an app cannot see which other apps handle a URL unless it
declares the intent in `<queries>`. Without it, opening a link fails on every
modern device and works perfectly on older ones - a silent, version-dependent
failure, which is the worst kind to debug and the easiest to ship.

`app/android/app/src/main/AndroidManifest.xml` declares an `ACTION_VIEW` /
`https` intent for exactly this. Adding any other scheme means adding it there
too.

---

### Kotlin's incremental compiler cannot close its caches under this repo path

The first Kotlin plugin dependency added to the app (`url_launcher_android`)
failed every release build with:

```
Could not close incremental caches in .../caches-jvm/jvm/kotlin:
  class-fq-name-to-source.tab, source-to-classes.tab, internal-name-to-source.tab
```

Deleting the module's build directory does not fix it; it fails again on the
next run. `kotlin.incremental=false` in `app/android/gradle.properties` does,
and costs seconds - this app has no Kotlin of its own, only what its plugins
bring.

It is a build-host problem rather than a code one (the space in the repo path
is the likely culprit), so it will look like a broken dependency to whoever
meets it next. It is not.

---

### A search-and-replace that matches one line in three widgets

Patching Dart by string replacement is normal here, and
`@override Widget build(BuildContext context) { final sky = Sky.of(context);`
is the first two lines of **every** widget in the file. A replace-all against it
inserted three copies of a block of methods into three different classes, and
the analyzer reported it as thirty-four unrelated errors about `setState` not
existing.

Any patch script used on this codebase should refuse when its anchor appears
more than once, rather than joining on all matches. Cheap to add, and the
failure it prevents does not look like what it is.

---

### There are two edge stores, and a projection can only see one

Curated edges ship with the syllabus and are the same for everyone. Asserted
edges are `EdgeAsserted` ops and belong to one person. Both are real and both
have to exist.

A projection is a pure fold over one person's log (I-2), so it holds only the
second. `Knowledge::workings` read `self.edges` and nothing else - which meant
**every explainer page was empty for every reader who had never drawn their own
edge**, which is every reader on their first day. The one day that decides
whether they come back.

No test caught it. Every test of `workings` built its edges as ops first,
because that was the only way the projection could see them, so the fixture and
the bug had the same shape.

`workings` now lives on `Session`, which is the only thing that holds both
stores, and unions them. **Any answer needing curated *and* personal facts
belongs on `Session` for the same reason** - a projection reaching for content
would have to be given it, and then it is not a fold any more.

**See:** ADR-0021, `crates/core/src/session.rs`,
`crates/core/src/projection/knowledge.rs`.

---

### A door nobody built looks exactly like a feature nobody wanted

`Session::with_graph` existed from the first commit, with a comment explaining
that content arrives with the app. **Neither boundary ever exposed it.** For
months every surface ran on an empty `ConceptGraph`: a map with only touched
concepts on it, `next_to_learn` with nothing to suggest, prerequisite diagnosis
with no prerequisites.

Nothing looked broken. An empty map on a new install looks like a new install.
The core's own tests passed because they build graphs directly, which the
surfaces could not do.

**A core API with no path to a surface is not a feature, it is a plan.** When
something in `Session` is not reachable from `brain-wire`, that is worth
noticing, because the gap does not announce itself from either side.

---

### `brain_map_nodes` returns touched concepts only, and that is deliberate

It answers with what the reader has *touched* - never the unlit remainder of the
syllabus. Sending thousands of nodes that never change across the boundary on
every render would be waste, so the surface completes the map from its own copy
of the content.

The trap is that this looks like a bug from the app side, twice: once when the
map is empty on a fresh install, and again when a syllabus loads and the map
*stays* empty because nobody wrote the merge. `_wholeMap` in `app/lib/main.dart`
is that merge, and it invents no temperature - touched concepts keep exactly
what the core said, everything else is unlit.

---

### Sorting a list of unlit concepts by id opens the map on quadratics

With nothing touched, every node is the same temperature, so the tie-break is
the whole ordering. Sorting by id puts `quant/algebra/...` above
`quant/arithmetic/...` because "a" sorts before "a" - and a beginner's first
screen becomes quadratic equations.

The content file is written in teaching order. A **stable** sort by temperature
alone keeps that order underneath, which is the only ordering a list of unlit
concepts can usefully have.

**See:** `app/lib/screens/map.dart`.

---

> TODO: this file grows as we build. An empty known-traps file after six months
> means people are not writing them down, not that there are no traps.

### The two status-bar brightness flags are set to opposite values
**Looks like:** a copy-paste error in `_ShellState._chrome`. `statusBarIconBrightness`
and `statusBarBrightness` describe the same bar and are given `light` and `dark`
for the same theme.

**Actually:** the two platforms name the field after different things.
Android's `statusBarIconBrightness` describes the **icons**, so a dark ground
wants `light` ones. iOS's `statusBarBrightness` describes the **background
behind** them, so the same dark ground is `dark` and iOS chooses light content
itself. Setting both to one value is how you get an invisible status bar on
exactly one platform - and, since nobody has a phone of each on the desk, how
you ship it.

**If you change it:** one of iOS or Android gets dark glyphs on a near-black
ground. It will not be the one you are testing on.

**See:** `app/lib/main.dart`, `_chrome`.

### `drawScale` is clamped at 1.5 when the type it follows goes to 2.0

**Looks like:** an off-by-one. The shell clamps text to 0.85-2.0, so the thing
that scales the drawings beside that text should obviously clamp to 2.0 too.

**Actually:** a tile is a *label* for its row and the row is the content. Text
at 200% is the reader asking to read the words; a 64pt icon beside them is that
request answered by pushing the words off the screen. Half again is where the
glyph still reads as the row's anchor without competing with it. The same
number carries the pip, the chevron and the rule inset under a row, so they all
stay in proportion to each other whatever the clamp bites at.

Note it is sampled — `scale(16) / 16` — rather than read. A non-linear text
scaler, which is what iOS's accessibility sizes are, has no single factor, only
a factor at a size.

**If you change it:** at 200% a row's tile is 64pt against a 60pt minimum row
height, the title gets whatever is left of a 360pt phone, and every list in the
app becomes a column of icons with captions.

**See:** `app/lib/design/kit.dart`, `drawScale`; the test `the tile grows with
the type, and the rule stays under the title`; §9a bug 11.

---

### `SkyBand` ignores text scaling while everything around it obeys it
**Looks like:** an accessibility miss. Every other component reads
`MediaQuery.textScalerOf`; the band is a flat 84pt at any type size.

**Actually:** the canvas is a picture, not text. Star positions are
`FNV-1a(concept_id, salt)` projected into the box, so **the box's proportions
are the coordinate system**. Scaling the band with the type would move every
star relative to every other one, and two people with different font settings
would be looking at genuinely different maps of the same knowledge. The map's
whole claim is that where a thing sits is stable.

**If you change it:** the one thing the map sells - *I know where my knowledge
lives* - stops being true across devices, and the phone stops agreeing with the
browser extension, which has no font setting at all.

**See:** `app/lib/design/field.dart`, ADR-0026, and the test
`type scaling the band is the same height however large the type is`.

### There is no `Navigator`, and back is handled by hand
**Looks like:** `PopScope(canPop: false)` at the root, and a hand-rolled stack
in `_dismissTop`. An obvious candidate for "just use routes".

**Actually:** the sheets are details of the destination underneath, not places
of their own - the navbar stays live and there is no stack to get lost in. The
cost of that is real and was paid in a bug: with nothing to pop, **Android's
back gesture walked past every open sheet and closed the app**, while iOS, which
has no system back, looked perfect. `_dismissTop` is that cost, paid in one
place, in the reverse of the order things open in.

**If you change it:** you inherit route transitions the motion table does not
describe, a navbar that has to be pushed with every route, and the concept sheet
losing the sky behind it - which is the only context that makes a concept mean
anything.

**See:** `app/lib/main.dart`, `_dismissTop`; `AndroidManifest.xml`,
`enableOnBackInvokedCallback`.

### `flutter test` measures a font the app does not ship
**Looks like:** tests are tests; the widget tree is the widget tree.

**Actually:** `flutter test` does not read the `fonts:` section of the pubspec.
Every family falls back to the test font, a monospaced box **wider than IBM Plex
Sans and much wider than Fraunces** - so any test that measures a layout is
measuring type the product never draws. It cuts both ways and both ways
happened: an overflow was reported in the review header that does not exist on a
phone, and a real one was hidden - four grade buttons passed their fit check
with the test font and broke `Again` across two lines at 200% on a 360pt phone
with the real one.

**If you change it:** drop `setUpAll(loadShippedFonts)` and every layout
assertion in the suite quietly starts describing a different product.

**See:** `app/test/fonts.dart`, `loadShippedFonts`; both harnesses call it in
`setUpAll` - `app/test/review_test.dart` and `app/test/shots/shots.dart`.

### `navRoom` is a constant and the padding under the navbar is not
**Looks like:** `navRoom = 96` is the room under the floating bar, so
`EdgeInsets.only(bottom: navRoom)` is the padding.

**Actually:** the bar floats `26 + MediaQuery.padding.bottom` off the bottom, so
what it occupies **grows with the gesture bar**. Padding by the constant clears
it on a phone with no bottom inset and is overlapped by it on every modern
Android and every iPhone since the X. The map's legend was the visible half of
that; the last row of a long list was the invisible half. Use
[`navRoomOf`](../app/lib/design/kit.dart).

**If you change it:** nothing fails, nothing overflows, and roughly 5 to 24
points of every scrolling screen sits under a translucent bar.

**See:** `app/lib/design/kit.dart`, `navRoomOf`; the test `the system bars the
room under the navbar grows with the gesture bar`.

### A width threshold has to measure the word, not the column
**Looks like:** `if (column >= 74) …` - a measurement, not a guess about the
text scaler, which is the rule this codebase already follows.

**Actually:** it measures the half of the problem that does not move. Available
width is fixed by the device; **what has to fit inside it doubles with the
reader's font size.** Four columns on a 360pt phone come to almost exactly 74,
so the check passed at 200% and `Again` and `Good` rendered broken across two
lines. `_Grades` now lays `Again` out at the reader's own scale and asks whether
*that* fits.

**If you change it:** the row is correct on the phone on your desk and broken on
the cheaper, narrower one nobody in the room owns.

**The rebuilt screen does neither.** `_GradeRow` stacks on
`drawScale(context) >= 1.35` - a threshold on the *text scaler*, not a
measurement of anything. That is the third option and the entry above is the
argument against it, so it is checked instead of trusted: `the grade row stacks
before the words stop fitting` in `app/test/review_test.dart` sweeps twelve type
sizes and asserts the margin never falls below 4pt. It is 5.5pt at the worst
size. If that test ever fails, go back to measuring the rendered word.

**And it happened a third time, on the primary action** (21 Sep 2026). The
capture key (ADR-0074) is a square of the capsule's own height, so at 200% on a
360pt phone it takes 104 points out of the foot's row and left the capsule about
160 for *Begin review*. It drew **"Begin re…"** - and `Capsule` has a comment
saying in as many words that the readout may drop a line but the verb may never
lose its last letters. `_Foot` now lays the verb out at the reader's scale and
stacks the key beneath it when it does not fit, which is also where the key
already sits on a day with nothing due.

**The second half of that fix is the part worth remembering.** Stacking makes
the foot twice as tall, and the list's bottom padding was the constant
`52 * drawScale + 40` - one object. A list that reserves less room than the foot
covers **buries its own last row with nowhere left to scroll**, and a camera
cannot see that either, because a photograph does not scroll. The reservation
and the arrangement now read one function, `_Foot.room`.

**Since 13 Nov 2026 (ADR-0177) Today's foot has no key**: the way in is the
labelled *Add* row in the page, so the capsule has the whole width and
`_Foot.room` is one capsule tall. The *Add* row meets the same trap its own
way - it measures its longest word at the reader's scale and goes two by two
rather than cut *Reminder* (`app/test/capture_test.dart`). If a key ever comes
back beside the capsule, so does the stacking above.

**See:** `app/lib/screens/review.dart`, `_GradeRow`;
`app/lib/screens/today.dart`, `_Foot`; `app/test/review_test.dart` and
`app/test/foot_test.dart` (both halves, each checked by breaking it).

### A screen reading a field the core does not send fails silently, and did
**Looks like:** `library['inbox_count']` - an obvious field on an obvious call.

**Actually:** `LibraryDto` carried three lists and no counts. Every read
returned null, `?? 0` turned that into zero, and the app drew a plausible
screen: the fourth destination never became the library, and **You** said
*nothing yet* under a heading with five unread things sitting behind it. Nothing
threw and no test failed - the widget test's own fixture had been written from
the screen's expectations rather than from the core's output. The counts are now
computed beside the lists they count.

**If you change it:** the same class of bug is available on every projection.
The defence is that a fixture must be copied from what `crates/wire` emits, and
the check is a test that compares the two.

**See:** `crates/wire/src/lib.rs`, `LibraryDto`; the test `the counts and the
lists are the same answer`.

### `brain_review` writes two ops for a card that only exists in the content
**Looks like:** one review, one `card_reviewed` op.

**Actually:** a card in the content bundle is not in the log until something
puts it there, so reviewing one mints a `card_created` op first. It matters to
anyone writing history by hand - a seeded log, a migration, a fixture: **a
`card_reviewed` op naming a card the log has never seen is accepted and does
nothing.** The symptom is a full op log and a completely unlit map.

**If you change it:** every hand-written history in the repo silently stops
seeding anything.

**See:** `crates/core/src/op.rs`, `CardCreated`. Confirmed on a device on
3 Sep 2026: one tap on *Good* wrote a `card_created` and a `card_reviewed`, in
that order, into `files/ops.jsonl`.

---

### A `late final` controller is first created in `dispose()`, and the framework calls the widget deactivated
**Looks like:** a disposal-order bug, or a framework quirk about `TickerMode`.
The stack blames `dispose()` calling `createTicker`, which reads like nonsense
because `dispose()` does not create anything.

**Actually:** a lazy field initialiser runs on **first touch**, and for a
controller that is never driven the first touch is the `.dispose()` call itself.
`vsync: this` calls `createTicker`, which looks up the `TickerMode` inherited
widget - and by `dispose()` the element is deactivated, so the lookup trips
*Looking up a deactivated widget's ancestor is unsafe*. It is an assertion:
**fatal in debug, silent in release**, where it becomes a lookup against a tree
that is no longer stable.

It has bitten twice, both times on the path that never animates:

- `SkyView` starts its ticker only in `SkyStyle.stream`, so every constellation
  sky - the Map, the Today band, the session close - reached `dispose()` having
  never touched it.
- `Review` opened with nothing due goes straight to the close screen and touches
  neither of its two controllers.

Both fixed the same way: create them eagerly in `initState`. **A controller that
was never driven costs nothing**, so there is no reason to defer one.

**If you change it:** it is invisible until a screen is *unmounted* without
having animated, which is the path least likely to have a test.

**See:** `app/lib/design/sky.dart` and `app/lib/screens/review.dart`, both
`initState`; the test `a session with nothing due says so and unmounts clean`.

---

### The camera photographed the previous shot's state, and every picture still looked plausible
**Looks like:** a screen that renders differently at 100% than at 85% for a
reason to do with type scaling.

**Actually:** `pumpWidget` **reuses the element tree when the widget types
match**, so a `StatefulWidget` keeps its `State` across shots. The camera shoots
the same screen a dozen times in a row - two phones, two themes, three type
sizes - which means every shot after the first inherits whatever the last one
left behind. An answer revealed for the 85% photograph was still revealed in the
100% one, and the shot after *that* failed looking for a button it had already
pressed. The failure is the lucky case: the 100% picture had already been
written, and it was wrong in a way nobody would question.

`_shoot` now wraps every screen in `KeyedSubtree(key: UniqueKey())`, which forces
a new element and a new `State` per photograph. `_open` in `review_test.dart`
does the same for the same reason.

**If you change it:** the goldens stop being independent of each other and start
depending on the order the loops happen to run in. Nothing fails; the pictures
just quietly stop meaning what their filenames say.

**See:** `app/test/shots/shots.dart`, `_shoot`; `app/test/review_test.dart`,
`_open`.

---

### Every destination drew perfectly and none of its taps worked
**Looks like:** a gesture problem - a missing `HitTestBehavior`, something
eating the pointer, an `IgnorePointer` set the wrong way round.

**Actually:** `_ShellState.build` *returns* the `ShellScope`, so the `context`
that build method holds is **above** the scope it creates. Passing that context
down - `widget.build(context, d)` - builds every destination against an element
that cannot see the shell, and `ShellScope.of` throws
*No ShellScope in scope* the moment a finger lands on a row.

Nothing catches it before a device. It is not a compile error, the screens draw
correctly, the goldens are all valid, and the widget tests pass because they
mount screens directly rather than through the shell. **The first symptom is a
tap that does nothing**, and only in debug does it announce itself - in release
the `assert` is compiled out and `scope!` throws a null error instead.

The peers now go through `Builder(builder: (c) => widget.build(c, d))`, which
puts them below the scope. **The sheets always had that `Builder`** and always
worked, which made the bug look like it was about sheets rather than about
context.

**If you change it:** `Today`'s *Review* row and its *open the Map* tap are the
two live call sites, and both die silently.

**See:** `app/lib/shell/shell.dart`, the `Builder` inside `peers`; found by
running the app on an emulator on 3 Sep 2026, having survived a full green
camera and test suite.

---

### A `const` widget showed a number that never changed again
**Looks like:** a stale projection, or `_reread` not firing. It fires.

**Actually:** two things combined, and neither is wrong alone.

`CoreHost.actOn` and `maybeActOn` use `findAncestorStateOfType`, which
**registers no dependency** — unlike `CoreHost.of`, which goes through an
`InheritedWidget`. So a widget reading a number that way is not rebuilt when the
core re-reads.

Normally its parent rebuilding would carry it along. But the widget was
`const _Backup()`, and Dart canonicalises const instances: Flutter's
`updateChild` sees `identical(newWidget, oldWidget)` and **skips the subtree
entirely**. The element is never rebuilt, so `build` never runs, so the number
stays at whatever it was the first time the screen was drawn.

The symptom was a backup row telling a reader with five ops in their log that it
held one. Nothing threw, nothing looked broken, and the number was right once.

**The fix is not to drop `const`.** It is to put the value in the snapshot that
already refreshes — `CoreView` — so the widget takes it as a parameter, stops
being const because its argument changes, and is rebuilt for the ordinary reason.

**If you change it:** any widget that reads live state through `actOn` rather
than `of` has this waiting for it, and `const` is the trigger. If a number on
screen is a fact from the core, it belongs on `CoreView`.

**See:** `app/lib/core/view.dart`, `CoreView.opCount`; `app/lib/screens/you.dart`,
`_Backup`.

---

### A segmented control with nothing selected in it
**Looks like:** the selection failed to save, or the control is broken.

**Actually:** the option list did not contain the value. The core's default
routine is **25 minutes**, and the control offered 10 / 20 / 40 — so a reader who
had never set a routine saw three options and no selection, which reads as
broken rather than as unset.

It is worse than it sounds, because it makes two different states look the same:
"you have not chosen" and "your choice is not in this list". A reader cannot tell
those apart and neither can a bug report.

**If you change it:** any control whose options are written on the surface while
the default lives in the core can drift apart silently. Either the option set
contains the core's default, or the control has an explicit "not set" state. It
must not have neither.

**See:** `app/lib/screens/you.dart`, `_Routine._lengths`;
`crates/wire/src/lib.rs`, the `None` arm of `routine`.

### There are two copies of the content, and the tests read the one nobody installs
**Looks like:** a duplicated directory somebody forgot to delete. `content/` and
`app/content/` hold the same four bundles, byte for byte.

**Actually:** Flutter will not take an asset directory above the package, so
`pubspec.yaml` can only name `content/` *inside* `app/`. The canonical copy is
the one at the repo root, because that is what `crates/wire/tests` reads and
what a server would serve.

The trap is the direction of the failure. Edit `content/gmat-quant.json`, fix a
wrong prerequisite, run the whole Rust suite: it goes green **against your fix**,
and the app ships the file from before it. Nothing about the app would look
wrong, because the old file is perfectly valid content.

**If you change it:** copy both, always. `the_content_the_app_ships_is_the_content_these_tests_read`
is what makes forgetting loud rather than silent — it compares the bytes of both
directories and names the file that drifted.

**See:** I-41; `crates/wire/tests/bundles.rs`; `app/pubspec.yaml`, the `assets:`
block.

### An explanation is content, and a workings page has none
**Looks like:** two features that overlap and should be merged — a concept has a
`explanation` in the bundle *and* a `brain_workings` page, both about "what this
idea is".

**Actually:** they are opposites and complementary. A workings page is a
**query** — what this stands on, what it is made of, what illustrates it, every
line drawn at *this* reader's temperature — and it contains no authored words at
all. An explanation is **authored prose**, the same for everybody on a release,
and it says what the thing is rather than where it sits.

**If you change it:** generating a workings page into prose would make the
graph's answer un-recomputable and per-user, and putting structure into an
explanation would make the moat a thing a curator writes 191 times instead of a
thing the DAG produces for free.

**See:** ADR-0034, ADR-0013; `crates/core/src/prose.rs`; the glossary entries
for **Workings** and **Explanation**.

### Two sets of activity that look like duplicates of each other
**Looks like:** `Companion` records every op into `active_days` *and* into
`active_half_hours`. One of them is obviously redundant.

**Actually:** they answer different questions and deliberately disagree.

- `active_days` counts **every op** — "a sign of life". It feeds rapport and
  rhythm, where opening the app at all is the thing being measured.
- `active_half_hours` counts **only work** (`is_work`: capture, annotation,
  authoring, knowledge, learning). It feeds `kept`, where the question is *did
  you study on the Mondays you promised*, and changing your theme on a Monday
  is not studying.

They also differ in granularity, for a separate reason: **a day number cannot
be re-localised after the fact.** A reader at −08:00 studying at 19:00 is
logged on the following UTC day, so a routine checked against `active_days`
scores every kept Monday as a missed one, for everybody in the Americas.

**If you change it:** collapsing them breaks one of the two questions silently —
the numbers stay plausible either way. The membership rule routes through
`OpKind::category` rather than listing variants, so a new op kind lands in a
category and follows the rule (I-15) instead of being forgotten.

**See:** `crates/core/src/projection/companion.rs`, `is_work`; ADR-0035; I-42.

### `promised` is a map per weekday, where one timestamp would obviously do
**Looks like:** over-engineering. The routine is one thing, set at one moment;
`Option<Timestamp>` says when.

**Actually:** it was one timestamp, and the bug only appeared on a device.
`kept`'s single offered action is **Drop Wednesday** — and taking it writes a
new `RoutineSet`, which reset the promise date, which erased four weeks of kept
Mondays the instant somebody followed the app's own advice.

Dropping Wednesday does not change the Monday commitment, so the Monday record
is still evidence about it. Days that stay keep their original date; days that
leave are forgotten, so putting one back later starts it fresh rather than
resurrecting failures from a stretch when nobody had promised anything.

**If you change it:** an app whose only suggestion punishes you for following it
is worse than one that suggests nothing. Three tests pin this —
`dropping_a_day_does_not_erase_the_record_of_the_days_that_stayed`,
`a_weekday_added_later_is_only_judged_from_when_it_was_added`, and
`a_day_taken_out_and_put_back_starts_again_rather_than_resuming`.

**See:** `crates/core/src/projection/companion.rs`, `promised`; ADR-0035.

### The Atlas contour radii are `_spacing * 1.9`, not `_spacing`
**Looks like:** two magic multipliers where the layout already publishes the
distance between two places. Somebody will "simplify" them to `_spacing`.
**Actually:** `_spacing` is the radius of the ground one place *owns* in the
sunflower, not the distance to its nearest neighbour. A sunflower is laid out so
each point owns a disc of `_spacing`, which puts two neighbours roughly
`1.85 x _spacing` apart. Drawn at the spacing, the ground around adjacent
concepts does not meet and the map draws as detached foam instead of as land.
**If you change it:** every district becomes a cluster of separate bubbles and
nobody can tell why, because both numbers look right.
**See:** `contourReach` / `shoreReach` in `app/lib/design/cartography.dart`,
ADR-0036.

### The Atlas draws terrain as contour lines and fills nothing
**Looks like:** a filled shape would be simpler, faster and more solid-looking.
Two earlier versions did exactly that.
**Actually:** filled discs unioned around each concept carry the same
information and read as **fog**. Contour lines stay crisp at every zoom, and
their spacing carries the gradient for free — close together is a steep edge,
far apart is a plain. It is also why the map survives being pulled right out:
a fill at that scale is a grey smear, and lines are still lines.
**If you change it:** the screen goes back to looking like cotton wool, which
is the specific thing the user rejected twice.
**See:** `_paintGround` in `app/lib/design/lenses.dart`, ADR-0036.

### An Atlas place dot does not scale with the zoom
**Looks like:** everything else on the canvas is under a zoom factor and the
pins are not, so they must have been missed.
**Actually:** a pin on a map is a constant size however far out you pull. The
land scales, the labels scale, the pin does not — because it is not a piece of
territory, it is a mark saying *something is here*. Scaled with the zoom, every
place is sub-pixel at the one zoom the map opens at.
**If you change it:** the map opens looking empty.
**See:** `placeRadius` in `app/lib/design/lenses.dart`.

### The helix yaw is clamped to about 54 degrees and cannot be spun freely
**Looks like:** an arbitrary limit on a rotation that would be more fun without
one.
**Actually:** the strands stand in a **row**. At a right angle the row is
edge-on and six domains collapse into one column — a view of nothing, one flick
away, with no obvious way back. The clamp is the same decision as the pitch
clamp and for the same reason.
**If you change it:** a normal drag lands the reader on a single vertical line
and the lens looks broken.
**See:** `_swing` in `app/lib/screens/atlas.dart`, ADR-0036.

### `AppRow` takes a `fill` colour and no caller passes it any more
**Looks like:** an unused parameter that should be deleted - and since 9 Dec
2026 it is.
**Actually:** the Atlas's callout was a glass group, and a row painting
`surface` inside it filled the glass in with an opaque rectangle; the blur was
still computed and still cost a render pass, it just could not be seen.
ADR-0207 made the callout a paper card of `PaperRow`s, so nothing passes
`fill`. It goes with `AppRow` when the old look is deleted (M7). The lesson
stays: a row inside glass must be transparent.
**See:** ADR-0207; `app/lib/design/kit.dart` (`AppRow`).

### `brain_map_edges` takes no clock and every neighbour of it does
**Looks like:** an oversight. Every other query on the boundary takes `now_ms`,
so somebody will add it "for consistency".
**Actually:** the shape of a syllabus is not a fact about a moment. A `Now`
parameter on this would be a lie about what the answer depends on, and it would
make a caller believe the edges can change under them between two renders.
**If you change it:** every surface starts re-fetching a constant on a timer.
**See:** ADR-0038.

### `wire::map_edges` serializes the same DTO the content bundle deserializes
**Looks like:** a struct doing two unrelated jobs, begging to be split into an
ingest type and a wire type.
**Actually:** the call exists *because* a surface had begun parsing content
bundles itself, which made it a second reader of a format the core owns. Giving
that surface a differently-shaped answer would have recreated the same problem
one layer along, in a place nobody would look. One struct is the guarantee that
the two spellings cannot drift.
**If you change it:** the bug comes back and is harder to see.
**See:** `EdgeDto` in `crates/wire/src/lib.rs`, ADR-0038.

### Today composes the diagnosis sentence itself, and I-9 says surfaces do not
**Looks like:** a straight violation of "every string arrives already worded
from the core".
**Actually:** a stated exception, not a precedent. `Companion` has no notice for
this yet; every *name* in the sentence is the core's; and the shape is fixed so
it cannot drift into a judgement about the person. It is written down here and
in ADR-0038 so it gets moved rather than copied.
**If you change it:** nothing, if you are moving it into `Companion`. That is
the intended repair.
**See:** `_Diagnoses` in `app/lib/screens/today.dart`.

### `_Themed` is a StatefulWidget and nothing in it appears to need state
**Looks like:** a stateless widget somebody upgraded for no reason - it reads a
palette and returns a tree.
**Actually:** it owns the `MapTarget` notifier, and that notifier has to survive
a rebuild. The palette changes on every brightness flip, and an
`InheritedNotifier` handed a *fresh* notifier each build notifies nobody - a
channel that silently never delivers, with no error anywhere.
**If you change it:** tapping a missing foundation on Today opens the Atlas on
whatever it was already showing, and only sometimes.
**See:** `app/lib/shell/target.dart`, ADR-0038.

### The seeded-log example asserts before it writes
**Looks like:** a redundant check - it just built the ops, of course they are
there.
**Actually:** the whole value of a fixture is that the state is in it. A seeder
that silently emits a log *without* the diagnosis sends the next person hunting
through a screen for a bug that is in the fixture, and that is a very long
afternoon.
**If you change it:** you will find out the hard way, once.
**See:** `crates/store/examples/seed_a_log.rs`, ADR-0038.

### Path measures every row with a `TextPainter` instead of using a row height
**Looks like:** an expensive layout pass where `56 * scale` would do, and a
`TextPainter` allocated per row on top of it.
**Actually:** a fixed row height has to fit the worst case - a two-line title
with a subline at 200% - so every short row pays for the longest one and the
screen goes back to nine concepts on a phone. It is also the only version that
cannot overflow: `56 * scale` clipped a wrapped title by three pixels at 200%,
which the camera caught and no assertion could.
**If you change it:** the screen loses half its density, or it overflows at a
text size you did not test at.
**See:** `_Layout.lay` in `app/lib/screens/path.dart`, ADR-0039.

### `_Stop` carries its own subtitle instead of the label widget building one
**Looks like:** state duplicated onto a model that already has the entry it
could compute from.
**Actually:** the layout has to know whether a row has a second line *before*
any widget for that row exists, because it is measuring heights. Two places
deciding whether a row has a subtitle is two places that will eventually
disagree, and the symptom is a row clipped by exactly one line.
**If you change it:** rows with sublines clip, intermittently, depending on
which branch of `_subtitle` they took.
**See:** `_subtitle` in `app/lib/screens/path.dart`.

### Path's waiting section is dotted rather than a lighter solid line
**Looks like:** a dashed line where an opacity change would be simpler and would
reuse the existing paint.
**Actually:** a lighter line is a line somebody has to compare against another
line to read, and there is no other line on screen once you have scrolled past
the boundary. A dotted line is unambiguous at a glance and it survives
greyscale, which two values of grey do not (I-35).
**If you change it:** the horizon stops being readable exactly when the reader
has scrolled to where it matters.
**See:** `_dotted` in `app/lib/screens/path.dart`, ADR-0039.

### `SkyView` fills its own background with `ground` on every paint
**Looks like:** a redundant full-size `drawRect`. Every caller already sits on
the ground, and the app root is a `ColoredBox(ground)`.
**Actually:** a glowing star is drawn with a `MaskFilter.blur`, and a blur in a
`CustomPainter` samples the **layer**, not this painter's own output - the same
hazard `_paintFade` records for blend modes. Inside a scroll view, with nothing
opaque underneath, the glow pulled in content scrolled past the viewport and
smeared a ghost of it across the sky. It is **dark-only** (`glow` is 0 in light)
and it showed up in a golden and never on a device.
**If you change it:** a faint mirror of the screen's own text appears at the top
of You, in dark, and you will not reproduce it by looking at a phone.
**See:** `_paintDust` in `app/lib/design/sky.dart`, ADR-0040.

### The sky's dust draws even when there are stars
**Looks like:** an empty state that forgot to turn itself off - the function was
literally called `_paintEmpty`.
**Actually:** the dust is **not concepts** and never becomes any; it is the
ground the map is drawn on, and there is no reason for ground to appear only
when nothing is on it. Drawn only when the sky was empty, a reader with four lit
concepts got four dots in a void, which reads as a rendering fault rather than
as a beginning. It is fainter than any real star at any temperature, so nothing
in it can be mistaken for something known.
**If you change it:** every early reader's sky looks broken, on Today as well as
on You.
**See:** `_paintDust` in `app/lib/design/sky.dart`, ADR-0040.

### You reads held-vs-total from `roadmap`, not from the census it sits under
**Looks like:** reaching past the data already on screen. The census is right
there and sums to the same number.
**Actually:** it sums to the same number *today*, because the census happens to
cover exactly the syllabus. Path states the same quantity from `roadmap`, and
two screens computing one fact two ways is how they drift - silently, and in a
direction nobody notices until a reader reports that two screens disagree.
**If you change it:** nothing, until the census stops covering the syllabus
exactly, and then two screens argue.
**See:** `_held` in `app/lib/screens/you.dart`, ADR-0039, ADR-0040.

### `AppRow.subtitleLines` exists and exactly one caller passes it
**Looks like:** a parameter added for one screen, which every guide says to
inline back into that screen.
**Actually:** a subline is normally a secondary fact, and rows scan better when
every one is the same height - which is why the default is 1 and why it should
stay. The exception is a row whose subline **is** the content: on day one the
curator's sentence about a roadmap is the thing somebody chooses on, and at one
line a third of them ended in "a process that can b…". Truncating that to keep
rows even is tidiness beating the reason the screen exists.
**If you change it:** the roadmap picker goes back to truncating the only line
on it that answers the question it asked.
**See:** `_Shelf` in `app/lib/screens/arrival.dart`, ADR-0041.

### `CoreView.examBlurb` returns empty instead of falling back to the id
**Looks like:** an inconsistency. `nameOf`, `examName` and `examGroup` all fall
back to something rather than to nothing.
**Actually:** those fall back because an id on screen is *obviously* a missing
name, and a reader can tell. A missing **sentence** is different - there is
nothing an id could stand in for, and a row is better with one line than with
`quiet` printed under its title as though that were a description.
**If you change it:** every roadmap whose bundle has no blurb gets its own id as
its description, on the first screen anybody sees.
**See:** `app/lib/core/view.dart`, ADR-0041.

### The arrival search matches the blurb as well as the name
**Looks like:** scope creep on a search that was deliberately a plain name
match, and a step toward the fuzzy matching ADR-0031 argues against.
**Actually:** it is still an exact substring match, just over more authored
text. It is there because most words only exist in the blurb - somebody looking
for "algorithms" wants Theory of DSA, and no roadmap has that word in its name.
Nothing about it is a guess, which is the property ADR-0031 actually protects.
**If you change it:** the search silently stops finding two thirds of what
people type.
**See:** `_matching` in `app/lib/screens/arrival.dart`, ADR-0041.

### The review answer grows with a `heightFactor` instead of just fading in
**Looks like:** an `Align` wrapping a `ClipRect` where an `Opacity` would do,
and the opacity is right there beside it already doing the fade.
**Actually:** the card is centred in the space it has, so the *height* of the
answer decides where the question sits. Fading a full-height answer in makes the
question jerk upward the instant it enters the tree. Growing the height on the
same curve as the fade makes the settle read as the card opening.
**If you change it:** the question jumps by roughly half the answer's height,
every single reveal, on the screen with the most minutes in it.
**See:** `_Card` in `app/lib/screens/review.dart`, ADR-0042.

### The maths notation script names its multiplication sites instead of matching
**Looks like:** five hardcoded strings where ` x ` -> ` × ` would do the lot.
**Actually:** `If -1 < x < 0, how do x, x^2 and x^3 compare?` contains ` x ` and
it is a **variable**. A blind replacement turns a real card into nonsense, and
nothing in either test suite reads card prose for sense - it would have shipped.
The script refuses to write if a named site has moved, so the failure is loud
rather than silent.
**If you change it:** you corrupt content, which is the moat, and no test
notices.
**See:** ADR-0042. The script lives with that ADR rather than in the repo,
because it is a one-time conversion and a permanent copy invites a second run.

### Content carries Unicode superscripts, not `^`, and nothing enforces it
**Looks like:** an inconsistency waiting to happen - the next author will type
`x^2` because that is what a keyboard does.
**Actually:** it *is* waiting to happen. All twenty-one sites were in
`gmat-quant.json`, the only bundle with algebra in it; the other twenty-six
roadmaps are prose. There is **no lint** over the content for this yet, so a new
maths bundle will arrive with carets and render as source code on the largest
text in the app.
**If you change it:** nothing today. Write the lint.
**See:** ADR-0042.

### `Roadmap::next` filters on `is_unlearned`, not `is_actionable`
**Looks like:** two predicates that mean the same thing, one of which should be
deleted.
**Actually:** they answer different questions. `is_actionable` means *nothing
underneath is missing*, which is as true of a concept somebody mastered a month
ago as of one they have never opened - and Path's **Ready now** band is right to
show both, because that band is the whole route. `is_unlearned` additionally
excludes `Mastered`, and it exists because `next_to_learn` feeds a heading on
the home screen that says **Next**. Telling somebody to go and learn what they
hold is a false claim on the first screen they see.
**If you change it:** Today offers mastered concepts as things to learn, and it
looks like a content problem rather than a scheduling one.
**See:** `crates/core/src/roadmap.rs`, ADR-0043.

### Today filters `Next` against the diagnosis, on the surface
**Looks like:** business logic in a widget, which this codebase otherwise
refuses - the core owns all logic and surfaces own none.
**Actually:** the core cannot know what else this screen is showing. Two answers
to two different questions have to be reconciled by whoever asked both, and no
other surface draws these two lists together. Without it, one screen names
"Factors and multiples" twice and "Integers" twice in adjacent blocks, which
reads as a bug and spends the best space on the screen repeating itself.
**If you change it:** the duplication comes back, and only when a diagnosis is
present - so it will be seen by readers and not by whoever is testing.
**See:** `_next` in `app/lib/screens/today.dart`, ADR-0043.

### Every segmented control on You carries a caption, even the obvious ones
**Looks like:** noise. *Automatic / Light / Dark* plainly means theme, so the
`THEME` label above it is redundant and somebody will delete it for cleanliness.
**Actually:** six of these sat under two headings with no labels at all, and
only that one was guessable. *Constellation / Stellar stream* said nothing about
what it applied to; *Plain / Warm / Roast* said nothing about what it changed;
*10 / 25 / 45 min* gave no unit of what. Labelling five and leaving the sixth
bare is worse than labelling all six - the reader then has to work out which
controls explain themselves and which do not.
**If you change it:** the screen goes back to being a column of anonymous pills,
which is the thing `taste` calls mystery meat.
**See:** `_Field` in `app/lib/screens/you.dart`, ADR-0044.

### Every concept in `skills.json` is weighted `core` with `papers_in_ten: 8`
**Looks like:** a copied constant that nobody thought about, and a syllabus
overlay doing no work.
**Actually:** these are short roadmaps - seven or eight concepts - where
everything genuinely is essential, and a uniform weight is the honest
description of that. It stops being honest the moment one of them grows
optional material, and there is nothing that will tell you when that happens.
**If you change it:** nothing today. But if you add a ninth concept to one of
these that is genuinely nice-to-have, give the whole roadmap real weights rather
than adding one more `core`.
**See:** `content/skills.json`, ADR-0045.

### A *missing* explanation is legal; a *blank* one is refused
**Looks like:** an inconsistency in validation - why refuse `"   "` and allow
the field to be absent?
**Actually:** absent means "written before explanations existed", which is true
of 244 concepts and must keep loading (ADR-0034). Blank means somebody wrote the
field and left it empty, which is a mistake worth catching. The consequence is
that **no test can see the 244 missing ones**, so the gap is invisible to CI and
only visible by opening a sheet.
**If you change it:** make it a per-bundle opt-in rather than a global switch,
or every old bundle stops loading at once.
**See:** `crates/wire/tests/bundles.rs`, ADR-0045.

### The map's ladder rung uses `ExamsChosen`, not `ConceptsLit`
**Looks like:** the odd one out. Three rungs count lit concepts and the map -
the most map-like feature of all - does not.
**Actually:** it did, twice, and both numbers were chosen when the Atlas drew
only *touched* concepts. ADR-0036 made it draw the whole syllabus, so there is a
world to look at the moment a roadmap is in scope and nothing to wait for. A
reader who had just chosen a syllabus was being told there was no map of it.
**If you change it:** the Atlas disappears for the first several sessions, which
is what it did before, and the tab reappearing later looks like a bug.
**See:** `LADDER` in `crates/core/src/projection/readiness.rs`, ADR-0046.

### `_triggerWords` branches on the count for `exams_chosen`
**Looks like:** a needless conditional - the string used to be one line.
**Actually:** two rungs use this trigger now (the map at one roadmap, subject
filters at two) and the fixed string said "with a second exam" for both. The
map's receipt then named a condition the reader had not met, on the screen whose
entire job is being honest about what the app decided and why.
**If you change it:** *What arrived* lies about one of the two.
**See:** `app/lib/screens/you.dart`, ADR-0046.

### `_frame` caps zoom at 2.4, not at 1
**Looks like:** an arbitrary number, and one that seems to allow zooming past
"the whole world fits".
**Actually:** it was 1.1, and a nine-concept roadmap needs about 1.4 to fill a
phone - so a short roadmap drew as a blob in the corner with the rest of the
window empty. The `_home` floor already refuses to frame a rect smaller than
about twenty places across, so there is nothing here for a low cap to protect
against.
**If you change it:** short roadmaps look broken, and only short ones, so it
survives every test on the shipped 338-concept world.
**See:** `_frame` in `app/lib/screens/atlas.dart`, ADR-0047.

### The share card is saved to a file rather than handed to a share sheet
**Looks like:** a half-finished feature - the row says "Save the image" where it
obviously wants to say "Share".
**Actually:** a system share sheet needs a platform channel per OS and this
project has none yet. Writing the PNG is the half that works today and is
honest about what it does; the share-sheet call is one line on top of it when
the channel exists. Naming the row "Share" before that would be the app claiming
something it cannot do.
**See:** `writeShareImage` in `app/lib/sheets/share.dart`, ADR-0047.

### `#[allow(...)]` goes ABOVE `#[no_mangle]`, never between it and the fn
**Looks like:** attribute order is cosmetic, and grouping the allow with the
signature reads better.
**Actually:** `crates/ffi/tests/header.rs` arms on a line equal to
`#[no_mangle]` and then reads the *next* line for the signature. Anything in
between makes the export invisible to the checker, which then reports the
function as "declared in the header but not exported" - a link error that does
not exist. It cost one debugging cycle to find.
**If you change it:** the header test fails and blames the header.
**See:** `brain_highlight_added_op` in `crates/ffi/src/lib.rs`, ADR-0048.

### `Session::notes()` exists and, for a long time, did not
**Looks like:** an ordinary accessor, one of several.
**Actually:** it is the reason the entire second-brain half of this product was
invisible. `Notes` - backlinks, unresolved links, block order, tags - was folded
on every op from the day it was written and had no accessor, so no wire function
could exist, so no surface could show a note. Four such holes were found in one
week; when adding a projection, **add the accessor, the wire function and a test
in the same change**, or the work is invisible and nothing fails.
**See:** ADR-0048.

### `markdown::Line.text` is not the source line, and `BlockUpserted` has no kind
**Looks like:** `Line.text` is the block's markdown, so storing it in
`BlockUpserted.text` — a field documented as *"the markdown source"* — is the
obvious thing.
**Actually:** `parse` **removes the marker that identified the block**. `# Bayes`
becomes a `Heading(1)` whose text is `Bayes`; `- prior` becomes a `Bullet` whose
text is `prior`. The op carries no kind, so nothing can put the marker back. A
note stored that way comes back from the log with every `#`, `- ` and `> ` gone
— all the words present, all the blocks present, all the links and tags and
backlinks correct, and the document ruined.
**Why nothing caught it for months:** every test wrote a paragraph, and for a
paragraph the stripped text and the source line are the same string.
**Now:** `Line` carries `source` as well as `text`, `blocks::reconcile` stores
and matches on `source`, and `Page::source()` joins them back into a document.
Store `line.source`, never `line.text`.
**See:** invariant I-46, ADR-0050.

### A sheet with a text field in it needs the keyboard inset, and an Overlay
**Looks like:** `Sheet` was fine — it had shipped for months.
**Actually:** it is anchored to `bottom: 0`, so the keyboard covers it, and
nothing in this app took text inside a sheet until the notes editor. It was
correct and untested at the same time. Separately, text selection handles and
the copy menu live in an `Overlay`; this app installs no `Navigator`, so nothing
provides one, and an `EditableText` that asks for handles without one **asserts
the moment it takes focus** — in the app and in every widget test that mounts
the screen.
**Now:** `Sheet` pads by `MediaQuery.viewInsetsOf(context).bottom` and drops its
ceiling by the same amount; `main.dart` installs one `Overlay` over the whole
app; and `Writing` asks `Overlay.maybeOf` and degrades to a field with no
handles rather than crashing when mounted bare by a test or the camera.
**See:** ADR-0050.

### A permission grant arrives after the finger has lifted
**Looks like:** the natural thing to do when the microphone is allowed is to
start listening, since that is what the reader was trying to do.
**Actually:** the dialog goes up while a finger is on a hold-to-talk button and
is answered *after* that finger has lifted. Starting on the grant opens the
microphone with nobody holding anything down and nothing on screen to stop it —
on a real device the status bar lights up and the app has no way to say why.
**Now:** `Speech.kt` sends `granted` and stops there; `Dictation` has an
`allowed` state and the sheet says "Allowed. Hold the button and talk." The
first press asks, the second one talks.
**See:** `app/test/voice_test.dart::a grant does not open the microphone`,
ADR-0051.

### `SpeechRecognizer.isRecognitionAvailable` lies on Android 11 and up
**Looks like:** a phone with no speech recogniser, so the feature is not offered.
**Actually:** package visibility. Without a `<queries>` entry for
`android.speech.RecognitionService` the app is not allowed to *see* a perfectly
good recogniser, and the failure is a button that is simply never drawn, with
nothing in the log to say why.
**See:** `app/android/app/src/main/AndroidManifest.xml`, ADR-0051.

### A field the core drops cannot be checked by comparing through the core
**Looks like:** `dumped_bundles.rs` loads the database's bundles and the files'
bundles through `load_content` and compares concepts, cards and edges. Thorough,
and green.
**Actually:** an exam's `name`, `blurb` and `group` are dropped at load on
purpose — the core renders nothing, so a display string it merely carried around
would be a second source of truth. Every surface reads them straight from the
bundle. So a comparison made *through the core* is structurally blind to them,
and no amount of care in those assertions would ever have helped.
`group` — the shelf a roadmap is filed under — was missing from the `exam` table
entirely: absent from the schema, written by neither `seed.py` nor `push.py`,
emitted by `bundle_json` never. All three existing checks passed while a
database-fed build filed all 38 roadmaps under "More".
**Now:** the column exists, both writers send it, the view emits it, and
`the_fields_the_core_drops_survive_the_database_anyway` compares those three
fields as **raw JSON**, deliberately not through the core. The general rule: when
the core discards something on purpose, that is precisely the thing a
core-level test can never check for you.
**See:** `crates/wire/tests/dumped_bundles.rs`, `db/schema.sql`,
`docs/runbooks/content-database.md`.

### `information` weights four concepts that `curious.json` declares
**Looks like:** a roadmap in `hard-won.json` reaching into another bundle, and
`curious.json` losing the property that made it the curious half — "in every
graph and in nobody's syllabus".
**Actually:** the alternative is illegal. `no_two_concepts_are_called_the_same
_thing` refuses a second concept called Compression, Information, Encryption or
Error correction, and it refuses it for a real reason: two stars with one name
split a reader's history between them depending on which roadmap they chose. A
concept is global (ADR-0003), so a second roadmap that wants one **overlays**
it. `lld` and `hld` have weighted `tech/dsa/complexity` this way since they were
written.
What actually made `curious.json` the curious half is that it ships **no `exams`
block of its own**, and that is still true — the overlay lives in the file that
wanted it. The comment in `_bundledContent` was corrected rather than left
standing.
**If you change it:** duplicating the four concepts into `tech/info/…` fails the
title test immediately; renaming the originals orphans every op that mentions
them, which is unrecoverable because content is not versioned per user.
**See:** `content/hard-won.json`, `content/curious.json`, ADR-0052.

### Two roadmaps got longer without anyone editing them
**Looks like:** `net` and `cs` changed their Path ordering, and nothing in
`roadmaps.json` or `skills.json` was touched.
**Actually:** `hard-won.json` adds `requires` edges that point *into* those
bundles — `tech/net/dns` requires `tech/diag/name-resolution`, `tech/net/tls`
requires `tech/diag/tls-debug`, `tech/cs/encoding` requires
`tech/edges/unicode`, `tech/linux/processes` requires `tech/diag/processes`.
That is deliberate: knowing what DNS is comes before debugging it, and the graph
is one graph, not one per bundle.
The consequence is that **a bundle can change another bundle's roadmap**, and
the only thing that will tell you is the learning order. `everything_this_build
_ships_loads_as_one_graph` checks the union is still acyclic; nothing checks
that an ordering you liked survived.
**If you change it:** dropping those edges makes each roadmap self-contained and
makes the graph a worse map, which is the thing the product is for.
**See:** `content/hard-won.json`, `crates/wire/tests/bundles.rs`, ADR-0052.

### Every multi-word method on the WASM boundary repeats its name in a `js_name`
**Looks like:** noisy duplication. `#[wasm_bindgen(js_name = checkIn)]` sitting
above `pub fn check_in` says the same thing twice, and wasm-bindgen is widely
assumed to camel-case exports on its own.
**Actually:** it does not. Without the attribute the method is exported under
its Rust name, so `brain.checkIn(...)` is `undefined` and the call throws at
runtime — in a service worker, where nobody is watching the console. Rust
cannot see the JavaScript that calls it and JavaScript cannot see the Rust, so
neither compiler catches the mismatch; only a test that runs both does.
**If you change it:** the method silently disappears from every surface that
calls it. On 15 Sep 2026 `duplicates_of_hash` was the one method in
`crates/wasm/src/lib.rs` missing the attribute, while `background.js` had called
`duplicatesOfHash` since the initial commit. Every capture threw, the extension
could not save at all, and fifteen checks in `worker.cjs` had been red since the
deduplication work landed — on a harness that was not in CI. Both are in CI now,
and `test/vendor.cjs` holds the locally built bundle in `extension/vendor/`
- which nothing rebuilds when the core changes - to the core's public API.
**See:** `extension/test/vendor.cjs`, `.github/workflows/check.yml`.

### A refold starts from the fitted curve, not from `Projections::default()`
**Looks like:** a needless special case. `Session::refold` builds
`Knowledge::with_params(...)` by hand, when `Projections::default()` would
rebuild every projection in one line, exactly as `Projection::rebuild` does.
**Actually:** the forgetting curve `refit` chose is not in any op. Everything
else a projection holds is a fold of the log; the fitted parameters are the one
thing that is not. A refold from `Default` produces a correct-looking session on
the population's curve.
**If you change it:** the first merge that brings in an op older than what is
already folded - every merge from a device that was offline - silently resets
the reader's personal curve, and every schedule after it is the average
person's. Nothing fails. `a_merge_that_refolds_keeps_the_readers_fitted_curve`
is the only thing that notices, and it was checked to.
**See:** `crates/core/src/session.rs` (`refold`), ADR-0067.

### Projections fold by time; `MemoryLog::iter` is by arrival
**Looks like:** `log.iter()` is the log in order, so folding it is replaying it.
**Actually:** positions are arrival order on this device (ADR-0018). After a
merge, another device's older op sits after newer ones of ours. Anything that
rebuilds a projection sorts by `Op::fold_key` first - `in_fold_order` in
`session.rs` - and `refit` and `refit_all` do too.
**If you change it:** a 1pm consent grant merged late overturns a 3pm revocation
on one device and not on the other, and a card's last review moves backwards in
time. `sessions_holding_the_same_ops_agree_whatever_order_they_arrived_in` goes
red. `Projections::rebuild(log.iter())` in a test is exactly the old
arrival-order fold, which is why the test proving that fixture really arrives
out of order uses it.
**See:** ADR-0067, I-50.

### Ops in one millisecond fold creations first, not by id
**Looks like:** noise. `(at, id)` is already a total order, so `OpKind::fold_rank`
in the middle of `Op::fold_key` seems to add nothing.
**Actually:** `review_ops` writes a curated card's creation and its first review
at the same instant, as `x~new` and `x`, and `"x"` sorts before `"x~new"`.
`Knowledge` drops a review of a card it has not seen. The rank puts
`CardCreated`, `CaptureSaved` and `NoteCreated` ahead of whatever acts on them
within a millisecond, which also repairs every log already stored that way.
**If you change it:** four tests in `crates/wire/tests/review_loop.rs` go red -
they are what caught it. In use, the reader's first answer to every curated card
disappears on the first merge or cold load, and the card comes back as new.
**See:** `OpKind::fold_rank`, ADR-0067.

### Op ids minted in one millisecond count upward instead of being random
**Looks like:** a ULID is a timestamp and sixteen random characters, and making
the random part add one looks like throwing randomness away.
**Actually:** ops that share a millisecond and a fold rank fold by id
(ADR-0067). With a fresh random tail on every id, a reminder the worker set and
then cleared in one millisecond folded in whichever order the characters fell,
so clearing sometimes did nothing. The ULID spec's monotonic mode fixes exactly
that: within a millisecond the next id is the previous tail plus one, so one
device's ids keep the order they were minted in. The ids are still unguessable
across devices, which is all their randomness was ever for.
**If you change it:** `worker.cjs` fails "clearing it takes it off the item" on
some runs and not others, which is how it was found - and on a device, the
second of two ops made in one millisecond can lose to the first.
**See:** `extension/src/lib/ulid.js`, `OpIdMint` in `app/lib/core/brain.dart`,
`extension/test/ulid.cjs`, `app/test/mint_test.dart`.

### The phone listens only while the app is in front of the reader
**Looks like:** a socket that should obviously stay open, so a browser can reach
the phone in somebody's pocket.
**Actually:** Android stops background servers and iOS will not accept
connections for a background app, so a listener that kept running would be one
that looks open and is not - the browser would fail in a way nothing explains.
`CoreHostState.didChangeAppLifecycleState` starts it on resume and stops it
otherwise, and the pairing sheet is the only thing that makes it answer a hello
at all. It is also the only time somebody could compare the six digits, which is
the whole defence.
**If you change it:** nothing fails in a test, and pairing becomes a thing that
happens while the reader is not looking at the phone.
**See:** `app/lib/core/link.dart`, ADR-0069.

### An extension reaching a private address is not documented behaviour
**Looks like:** the exchange works, so Chrome allows it.
**Actually:** Local Network Access gates requests from *websites* to private
addresses, and Chrome does not document what it does for an extension holding
host permissions. Everything here was verified against a second core in Node
(`worker.cjs`), which proves the protocol and cannot prove the browser will
dial. **The first real load is where that gets answered**, and if Chrome
prompts, the prompt is the reader's to accept.
**If you change it:** nothing in CI notices either way.
**See:** ADR-0069 "What it costs", `extension/src/background.js` (`toPhone`).

### A page module with no imports is evaluated once, whatever the query says
**Looks like:** `await import(url + "?v=" + n)` re-runs a module per test, the
way `worker.cjs` re-imports the worker between generations.
**Actually:** Node re-evaluated `todo.js`, which has a static import, and did
**not** re-evaluate `fading.js`, which has none - the second dynamic import
resolved without running a line. It reads as a passing test, because the checks
that survive an unrun page are exactly the ones asserting an absence: `hidden`
starts false and `textContent` starts empty, so "draws no rows" and "nothing is
shown" pass on a page nothing touched. Four checks in the first `fading.cjs`
were green for that reason before they were red.
**If you change it:** a page test goes green while testing nothing at all.
`fading.cjs` runs the source under `vm` once per draw, as `page.cjs` does, and
both page tests start every fake at a sentinel so a check can only pass if the
page actually wrote.
**See:** the header of `extension/test/fading.cjs`, `extension/test/page.cjs`.

### A provider echoes a rejected key back at you
**Looks like:** the helpful thing to do with a failed model call is to show what
the provider said. It is a real sentence written for a developer, and it names
the problem better than anything we could write.
**Actually:** OpenAI answers a bad key with `Incorrect API key provided:
sk-proj-abc***xyz`, and a surface that shows that sentence also logs it, keeps it
in a crash report, and invites a person to paste it into a bug. So `ai::refusal`
answers 401 and 403 with a sentence of **ours** and repeats nothing - while still
passing a provider's own words through for the statuses where they help, like a
model name that no longer exists.
**If you change it:** a key fragment leaves the device by the one route I-52
cannot close, because this one comes *back* rather than going out.
**See:** `crates/wire/src/ai.rs`, `wire/tests/your_own_key.rs::a_refused_key_says_so_and_repeats_nothing_the_provider_said`.

### `max_tokens` is not a thing every OpenAI-shaped provider accepts
**Looks like:** a cost control every provider understands, and the obvious way to
stop a wordy model spending somebody's free quota.
**Actually:** OpenAI's newer models **refuse the request outright** if it carries
`max_tokens`, asking for `max_completion_tokens` instead - and that name is not
understood by every copy of the shape, which is the whole reason one shape was
worth having. So the OpenAI dialect sends no cap at all and the length is held by
the job's own word limit and by `Proposed::check`. The Anthropic dialect, which
has exactly one spelling, does send `max_tokens`.
**If you change it:** adding a cap "for safety" makes every call to those models
fail with a 400 that reads like a key problem.
**See:** the `Dialect::OpenAi` arm of `ai::request`, and ADR-0070's consequences.

### The WASM boundary throws a string, not an `Error`

`wasm-bindgen` maps a Rust `Err(String)` onto a thrown **JavaScript string**.
Not an `Error` — a primitive. So this, which is what everybody writes:

```js
try { brain.aiAnswer(purpose, dialect, status, body); }
catch (error) { show(error.message); }          // undefined, every time
```

renders **nothing at all**, because a string has no `.message`. Every sentence
the core writes for a person — *the provider refused this key*, *that address
would send your key over the open internet* — disappears into an empty space
where the reason should be, and the screen still looks like it is working.

Found by a mutation check on `extension/test/ai.cjs` (19 Sep 2026): removing
the normalising wrapper left every test green except the one that reads the
refusal text back.

`extension/src/lib/ai.js` has `fromCore()` for this, and
`background.js`'s dispatcher already did the equivalent with
`String(error?.message ?? error)`. **Anything new that calls the boundary
directly needs one or the other.** `app/lib/core/brain.dart` is not affected —
the C boundary reports failure differently and the Dart side raises a real
`BrainError`.

---

### `pushSheet` hands the shell a widget with no ground under it
**Looks like:** `showGrown` and `pushSheet` are two names for one thing, so a
screen handed to either gets the same chrome around it.
**Actually:** `showGrown` wraps its child in `Grown` — scrim, panel, grip, a
spoken way out (`showSheet` and its `Sheet` did the same until they were
deleted in M6). **`pushSheet` wraps it in nothing.** The shell draws what it
is given at `Positioned.fill`, directly over the live destination. What is
pushed that way - `Review`, and a `Room` (Settings, the Atlas, Curious since
M6) - therefore owes two things nothing else in the app owes: an opaque
ground, and a drawn way out. A `Room` brings both; Review paints its own.

Curious owed both and had neither. It returned a bare `CustomScrollView`, so
Today showed straight through it — two full screens of text on top of one
another, stable, not a transition — and it could only be left with Android's
system back, which **iOS does not have**, and this is not a route so it cannot
be edge-swiped either.

**If you change it:** nothing catches this. The analyzer was clean, 173 widget
tests passed and the camera shoots every screen *standing on its own*, where
there is nothing behind it to show through. Found by opening the app.
**See:** `app/test/modes_test.dart`, which asserts both for Curious's room.

### `dismissTop` starts a sheet leaving; it does not remove it
**Looks like:** `ShellScope.dismissTop()` removes the top sheet, so a sheet
that has finished its own close animation can call it to get off the stack.
**Actually:** since 5 Dec 2026 (R0) a sheet (`Grown`) or a `Room` hands the
shell a `SheetHandle`, and `dismissTop` - from system back or any button - asks that
sheet to **animate out**. The sheet then removes **itself** through
`ShellScope.removeSheet(context)`, by identity. A dozen sheets close and open
the next in one tap (`dismissTop` then `showNote`), so by the time the first
has finished leaving, the top of the stack is the second. A sheet that called
`dismissTop` at the end of its animation would close the new one, or start
its own close again and never leave.
**If you change it:** a mode pushed bare with `pushSheet` and no handle is
still removed at once, as before. Give a new kind of sheet a handle, and end
its leaving with `removeSheet`.
**See:** `app/test/shell_test.dart` ("closing one sheet and opening the next
keeps the next"); `app/lib/shell/grow.dart` `_pop`.

### A hidden destination shows what it showed when it was last on screen
**Looks like:** a destination behind the current one is out of date after a
write - the Path tab still shows yesterday's count while Today is up - and it
looks like a missed refresh.
**Actually:** deliberate (R0, 5 Dec 2026). Every write re-reads the core and
rebuilds the shell with a new `build`; the shell hands a **hidden** peer the
widget it built last time (`_shown` in `shell.dart`), so three whole screens
are not laid out for nothing on every tick. The peer is rebuilt with the
latest answer the frame it is shown. A widget inside a peer that reads
`CoreHost.of` still hears changes, which is fine.
**If you change it:** passing every peer a fresh widget again brings back four
screens built per write. Anything in a hidden peer that must run while hidden
(a timer, a listener) has to own its own subscription, not rely on rebuilds.
**See:** `app/test/shell_test.dart` ("a hidden peer is not rebuilt when the
shell is").

### `--load-extension` starts Chrome and loads no extension
**Looks like:** the extension is broken, or the manifest is refused: Chrome
starts fine and no service-worker target ever appears.
**Actually:** Chrome 138 removed the switch. It is now ignored **silently** —
no warning on stderr, no entry in `chrome://extensions`, nothing. The route
that still works is the CDP command `Extensions.loadUnpacked`, behind
`--enable-unsafe-extension-debugging`.

A second one waits right behind it: a content script runs in its **own
execution context**, so `Runtime.evaluate` in the page's main world finds no
`chrome.runtime` at all. That is the isolation working, and it looks exactly
like the extension not being there. Find the context whose `auxData.type` is
`isolated`.
**If you change it:** `extension/test/browser.cjs` does both correctly; start
from it rather than from a blank file.
**See:** `docs/runbooks/build-and-load-the-extension.md`, "Without touching a
mouse".

### `cargo build` does not update the core any surface actually runs
**Looks like:** you changed `crates/`, the whole sweep is green, so the change
is in.
**Actually:** three surfaces consume one core and **each carries its own
compiled copy, copied by hand** — two `libbrain.so`, two `libbrain.a`, one
`brain_bg.wasm`. Nothing rebuilds them for you, and nothing in `cargo test`,
`cargo clippy`, `flutter analyze`, `flutter test` or any extension harness
looks at one.

On 20 Sep 2026 `libbrain.so` was seven days behind and missing twenty exports
`brain.dart` looks up by name, so the Android app could not start — for a week,
green the whole time. The schema guard in `brain.dart` only fires when the
schema *number* moved; a changed interval or a new export moves nothing it can
see.
**If you change it:** `node tools/core-freshness.cjs` now compares a content
fingerprint of `crates/` against a `.built-from` stamp beside each artefact, and
runs in the sweep and in CI. Rebuild and `--record` in the same breath.
**See:** `docs/runbooks/build-for-mobile.md`, "The check that would have caught
it".

### `--record` used to certify cores nobody had built
**Looks like:** the freshness tool's own instructions are wrong — the runbooks
say "rebuild, then `node tools/core-freshness.cjs --record` in the same
breath", and that is one command stamping three artefacts.
**Actually:** it was wrong, and the tool built to catch stale cores made one
fresh by fiat **an hour after it was written**. `--record` stamped every
artefact *present*, not every artefact rebuilt. On 20 Sep 2026 two `.so` files
were rebuilt, the documented `--record` was run, and the week-old
`brain_bg.wasm` went from STALE to current with no build behind it — the exact
failure the tool exists to prevent, now with a green tick on it.

`--record` now refuses to stamp an artefact older than the newest file in
`crates/`. That is an mtime comparison, which is the thing the fingerprint
exists to avoid — and it is right here for the opposite reason: the question is
not *were these bytes built from these sources* (a clone's dates cannot answer
that) but *did this file get written after the last source edit, on this
machine, just now*. A build writes the file; an untouched artefact keeps
yesterday's date and is refused, loudly.
**If you change it:** `--all` is the escape hatch, for an artefact genuinely
built elsewhere, and it says in the output that it was used. Do not reach for it
to make a red line go green.
**See:** `tools/core-freshness.cjs`, the "Why `--record` refuses" block.

### `extension/test/vendor.cjs` named the wrong build as the stale one
**Looks like:** the harness says the shipped bundle disagrees with the core and
tells you to rebuild `extension/vendor/brain`. You do. It fails identically.
**Actually:** it compares two builds — the shipped `--target web` bundle and the
`--target nodejs` one under `target/wasm-nodetest` that the other harnesses run
against — and either can be the stale one. Every declaration appearing as
`vendor/ still has` means the shipped bundle is the **newer** one and the
reference nobody rebuilt is behind. The message named vendor either way.
**If you change it:** the advice now branches on the direction. `is missing`
means rebuild vendor; `still has` alone means rebuild the nodejs target.
**See:** the ship-check sweep, which lists both builds for this reason.

### A row reading `CoreHost.of` crashes the camera and several tests
**Looks like:** `CoreHost.of(context)` is how every screen reads the core, so a
new row in You should use it.
**Actually:** it ends in `!`, and **the camera photographs every destination
standing alone**, with no host above it — as do several widget tests. A row
using it turns a photograph into a crash, and the failure is sixteen unrelated
tests reporting `Null check operator used on a null value` inside a widget that
did nothing wrong.

`maybeActOn` existed for this and has always said so; what did not exist was a
*subscribing* nullable read, so a row needing to rebuild when a consent changed
had no correct option and reached for `of`. `CoreHost.maybeOf` is that read.
**If you change it:** a widget that only looks at something optional wants
`maybeOf` (subscribes, tolerates absence) or `maybeActOn` (neither). Reserve
`of` for a screen that genuinely cannot exist without a log.
**See:** `app/lib/core/view.dart`, the three accessors together.

### `find.text` misses every section label on Today
**Looks like:** the band is not being drawn — the screen clearly says *While you
are here* and `find.text('While you are here')` finds nothing.
**Actually:** `SectionLabel` draws `text.toUpperCase()` and hands the readable
form to `Semantics`. The widget's `data` is the shouted version, which is what
an exact finder compares against.
**If you change it:** find it the way a screen reader does —
`find.bySemanticsLabel('While you are here')` — which is also the assertion
worth making, because a label nobody can hear is a bug the shouted string would
have hidden.
**See:** `app/test/compose_test.dart`, `app/lib/design/instrument.dart`.

### The camera fails 122 of 122 on a Flutter newer than CI's pin
**Looks like:** `flutter test test/shots/shots.dart` fails every shot at once,
each one 1.5-2.5% and tens of thousands of pixels different, on a tree where
`flutter analyze`, `flutter test`, `cargo test` and every extension harness
are green. A whole-suite failure reads like something structural broke.
**Actually:** open `test/shots/failures/<name>_isolatedDiff.png`. If the diff
is the *outline of every glyph* and nothing else — no moved box, no changed
fill, no shifted baseline — it is text antialiasing, and the app is fine.
Flutter's text raster changes between releases. The goldens are recorded on
the version `.github/workflows/check.yml` pins (**3.44.6** as of 20 Sep 2026)
and `flutter --version` locally was 3.47.4; CI stayed green throughout.
**If you change it:** do **not** `--update-goldens` to make it pass. Goldens
re-recorded on a newer local Flutter fail on CI's pinned one, which is the same
bug pointed the other way and harder to see. Either match CI's version locally,
or read the diffs and move on. Re-recording is correct only when the pin in
`check.yml` moves, and then it is that change's job.
Note that `flutter pub get` on the newer SDK also rewrites `app/pubspec.lock`
(`meta`, `test_api`, `vector_math`, `matcher` are SDK-constrained) — that
churn is not yours and should not be committed with unrelated work.
**See:** `.github/workflows/check.yml`, `app/test/shots/shots.dart`.

### The app dies a second after launch, and only for a reader who allowed screenshots
**Looks like:** the app opens, draws Today, and the process disappears a
second or two later. Every launch, forever after — never on the emulator, and
never for somebody who has not turned screenshot catching on. `flutter
analyze`, `flutter test`, the camera, `cargo test` and `core-freshness` are all
green, because not one of them starts a foreground service.
**Actually:** `MediaProvider` parses the `sortOrder` string and, from Android
11, rejects any SQL token in it. `"${MediaStore.Images.Media._ID} DESC LIMIT 1"`
throws `IllegalArgumentException: Invalid token LIMIT` on **every** device this
app supports, since `minSdk` is 33. It threw inside `Noticing.onStartCommand`,
on the main thread, where the only `catch` named `SecurityException` — so it
took the process with it. The watcher is started from `_matchWatchers` on every
reread, and the grant is an op, so the log guarantees it happens again next
launch: an append-only permission turns a one-off crash into a brick.
**If you change it:** `LIMIT` belongs in the query-arguments `Bundle`
(`QUERY_ARG_LIMIT`, with `QUERY_ARG_SORT_COLUMNS` and
`QUERY_ARG_SORT_DIRECTION`), never in the sort order. Both overloads compile
and only one of them answers. More generally: **a watcher that runs beside the
reader may never crash the app** — it has no screen to fail on, so every
provider call in one needs a catch wide enough to survive a provider that will
not answer.
**Caught by:** nothing in the repo. It needs a device with the feature on, and
that is the same gap `ShellScope` and `pushSheet` sit in — see the top of this
file and the note in `AGENTS.md` about running it on a device.
**See:** `app/lib/core/view.dart` (`_matchWatchers`), ADR-0080.
**Since 23 Sep 2026 the watcher is gone** (ADR-0083: screenshots arrive by
share) and `Noticing.kt` with it - but the shape this entry describes is not:
anything a grant starts on every reread can brick a launch the same way. What
now stands in front of it is ADR-0084: two launches that die early make the
next one start safe (`core/launches.dart`), with nothing a grant would start
started and one tap on Today to turn it back on.

### Running `make-logo.cjs` rewrites all 22 icons and changes no pixel
**Looks like:** you add one icon target, run
`node tools/make-logo.cjs`, and `git status` shows every Android mipmap,
all fifteen iOS sizes and all four extension icons modified. It reads as
though the drawing changed.
**Actually:** it did not. The generator writes a PNG by hand and compresses
the scanlines with `zlib.deflateSync(raw, { level: 9 })`. The *pixels* are
deterministic; the deflate stream is not, because Node versions bundle
different zlib builds. Measured 22 Sep 2026: the 1024 iOS icon went 17,808 →
18,055 bytes with **byte-identical inflated scanlines** (3,146,752 bytes both
times), and the same held for every icon checked.
**If you change it:** regenerate only what you actually added, and
`git checkout --` the rest. Committing the churn makes twenty-two binary
files part of an unrelated diff and buries the one icon that did change — the
same argument as the `pubspec.lock` note on the camera trap above.

To tell churn from a real change, inflate both IDATs and compare the raw
scanlines rather than the file bytes. File size says nothing here.
**See:** `tools/make-logo.cjs` (the `chunk("IDAT", …)` line), ADR-0082.

### A camera left red hides the next defect inside the last one's drift
**Looks like:** the golden suite has been failing for a while, everybody knows
why - a feature landed and the shots were never re-recorded - and the failures
are "just drift".

**Actually:** a golden is the only check here that can see a layout, so drift is
also where a real defect goes to hide. Measured 22 Sep 2026: the camera had been
red since **12 Sep**, 28 of 122 shots, while ten days of features landed. Inside
that drift were **two defects nothing else could catch** - the primary action
reading "Begin re…" at 200%, and the Atlas printing map names straight through
its own lettering. Both had been on the branch for days. Neither was drift.

This is the same shape as the stale `libbrain.so` in September: every other
check green, and the one nobody ran holding the answer.

**If you change it:** `flutter test` deliberately does not collect the camera
(it is `shots.dart`, not `shots_test.dart`), and **CI cannot run it** - the
goldens are rendered on Windows and Linux font rasterisation would fail them on
a difference that is not a regression. So nothing anywhere will tell you it is
red. Run it, and re-record in the same change as the feature that moved it:
`flutter test test/shots/shots.dart --update-goldens`.

**Read the diff before recording.** `test/shots/failures/` holds
`*_masterImage.png` and `*_testImage.png` side by side for every failure, and
looking at them is the whole point - `--update-goldens` on an unexamined
failure writes the defect into the record as though it were the design.

**See:** `app/test/shots/shots.dart`, `.claude/skills/ship-check/SKILL.md`.

### The map's collision list cannot see the chrome on top of it
**Looks like:** `TerrainPainter._paintLabels` opens by refusing to let two names
overlap - "a map that lets two names overlap has made both unreadable and looks
like a rendering fault" - and it does exactly that, correctly, for every name it
draws.

**Actually:** the title, the lens switch and the two words at the foot (since
ADR-0207: the room's head and the door at the foot) are
**widgets in the screen's `Stack`**, not entries in that list, so the painter
never knew they were there and went on printing names underneath them. It became
visible the moment the Curious panel became lettering (`_MapWord`, 20 Sep 2026):
the panel had an opaque ground and hid the collision, and lettering does not. At
100% it drew *What no syllabus claims* through *The filesystem tree*; at 200% on
a 360pt phone, through *Theory of DSA*.

`_paintLabels` now seeds `taken` with the two chrome bands - the same
`insetTop`/`insetBottom` the camera is already framed into, so what the map
declines to **name** and what it declines to **place** cannot drift apart. At
the foot the band is a row taller than the lettering when nothing has been
saved; one name fewer is the cheap side of that, and a name under the navbar's
blur was never readable anyway.

**If you change it:** anything else that floats over the map owes the painter
its rect. A widget over a `CustomPainter` is invisible to the painter by
construction, and this class of fault looks like a rendering bug rather than a
layout one.

**See:** `app/lib/design/lenses.dart` (`_paintLabels`),
`app/lib/screens/atlas.dart` (`_chromeTop`, `_chromeBottom`: since ADR-0207
the room's head, measured by `RoomHead.heightFor`, and the *How things work*
capsule, `_Foot.heightFor`).

### A card graded in the popup counted for nothing, for as long as the popup had review
**Looks like:** grading works. The card goes away, the next one comes, the
ladder advances (*"You reviewed your first card"*), and the worker harness is
green. But no star lights, the census still says every concept is unlit, and
the same card is due again tomorrow - silently, for every syllabus card ever
graded in the browser.
**Actually:** a curated question is not in the reader's log until they first
answer it, and every projection drops a review of a card it has never heard
of. The worker built the review with the bare `cardReviewedOp`, which is right
only for a card the log already holds; `brain_wire::review_ops` exists for this
and copies the card in first. The phone has always called `brain_review` for
exactly this reason, and `brain.dart`'s header warns about it - the extension
was never told. The ladder advanced because it counts the op, which is what
made it look as if it worked.
**If you change it:** a surface records **what `reviewOps` returns, in order**
(creation, then review), never a hand-built review. `extension/test/worker.cjs`
now grades a syllabus card and asserts the concept lit and the card left the
queue - and was checked by putting the bare builder back.
**Caught by:** `node extension/test/camera.cjs` on 23 Sep 2026: six cards
graded, and a census reading *"49 untouched"* beside them.
**See:** `extension/src/background.js` (`grade`), `crates/wire/src/lib.rs`
(`review_ops`).

### `Knowledge::recall` says 1.0 for a concept nobody has answered anything about
**Looks like:** the right function for "how much of this does the reader
remember". It is the mean retrievability of a concept's cards, it is what the
temperature reads, and for a concept with a reviewed card it gives exactly the
number you want.
**Actually:** for a concept with **no answered card** it returns `1.0`, by
design - "so callers never have to special-case emptiness" - which is right for
*is this slipping* (nothing is) and exactly wrong for *could the reader recall
it*. A concept only **seen** - a page saved about it, its Workings read - comes
out fully remembered. Harmless while opening Workings was the only such touch;
since ADR-0090 files every save against up to six concepts, two saved pages
made an 80% moon, and the exam outlook told a reader who had kept three links
that they *hold* six things, now and on the day.
**If you change it:** ask `Knowledge::recalled`, which answers `None` when
nothing has been answered, for anything that sums or shows how much is
remembered. `recall` stays for the one question it is right for. I-61.
**See:** `crates/core/src/projection/knowledge.rs`, `Session::within_recall`,
`Session::outlook`, ADR-0092 §6.

### The review queue introduced every reader to GMAT first
**Looks like:** the intake is careful - met concepts first, then the graph's
learning order, then id, all total so every surface agrees - and on a GMAT
fixture it is exactly right.
**Actually:** it ranked **every card loaded**, and every phone carries the GMAT
bundle as its seed. `quant/...` sorts ahead of `tech/...`, so a reader following
Frontend was asked *"Is zero even, odd, or neither?"* ten times over while
Today's headline said *HTML and semantics next*. The roadmap, census and sky
were scoped to the reader's paths; the queue was the one thing that was not,
and no test had a second path loaded.
**If you change it:** a test of anything scoped to a path needs **two bundles
loaded and the other one chosen** - `wire/tests/exam_scope.rs::a_reader_following_frontend_is_asked_frontend_and_nothing_from_gmat`
is the shape. I-63, ADR-0093.
**Caught by:** the emulator, 26 Sep 2026, checking that one answer waxes the
moon - it could not, because the answer was about the wrong path.

### A name on the Atlas could run straight through a star
**Looks like:** the collision list above - chrome first, then names in priority
order - means nothing is drawn over anything.
**Actually:** it held names apart from names and from chrome, and **never from
the pins**. With the old sunflower's spacing nobody noticed; once districts
were packed by their links (ADR-0091), *Factors and multiples* ran through
*Integers*, and *Integers* lost its own name. Every lit or traced pin now
reserves its ground first, and a name tries below, right, left and above before
it is dropped.
**If you change it:** `TerrainPainter.named` records every name laid, and
`app/test/atlas_test.dart::no name is drawn across a star the reader knows`
checks them against the lit pins at four zooms. I-64.

### `wasm-pack` in Git Bash is a broken npm shim
**Looks like:** `wasm-pack build ...` exactly as the ship-check writes it.
**Actually:** on this Windows machine the `wasm-pack` on Git Bash's `PATH` is
npm's shim, which runs a script at `npm/node_modules/node/bin/node` that fails
with `line 1: This: command not found` before building anything - and the
freshness check then reports the extension's core stale, which reads like a
build problem rather than a launcher one.
**If you change it:** call the binary directly:
`"$(npm root -g)/wasm-pack/binary/wasm-pack.exe" build --target web ...`
(and `--target nodejs` for the harnesses' build).

### A Today golden dated on any other day than its fixture's photographs a false season
**Looks like:** the camera fixes the date the eyebrow shows so a golden does
not fail every morning, and any fixed date will do.
**Actually:** since ADR-0092 the eyebrow carries the **season the core answered
for the fixture's own instant**. The week-in fixture was answered on 2 Sep 2026
(End of Heat) and the shot said 10 Sep - which would have printed *10 SEP · END
OF HEAT*, a label that was never true (White Dew began on the 7th). Each Today
shot is now dated on its fixture's day.
**If you change it:** regenerate the fixture and move the shot's `now` together,
or neither.

### A destination that adds the navbar's height floats a navbar too high
**Looks like:** `MediaQuery.paddingOf(context).bottom + M.navRoom` - the safe
area plus room for the bar, which is what every mobile tutorial writes.
**Actually:** the shell has **already** added the bar's height to the bottom
padding of every destination it draws a bar over (`navBarHeight`, in
`shell.dart`), precisely so no screen does this. The Atlas did, twice: its
panel floated about seventy points above the bar with the map showing through
the gap - the owner's "pop-up and gap" on 26 Sep 2026 - and its label band at
the foot was reserved a navbar too high. The camera frames the Atlas without a
shell, so it photographed the gap as normal.
**If you change it:** read one number, `paddingOf(context).bottom`, and add
only your own spacing. I-66.

### A multi-line field only takes a tap on its first line
**Looks like:** `Writing(rows: 3)` draws a well three rows tall, so the whole
well is the field.
**Actually:** the `EditableText` inside it is only as tall as what is typed.
Empty, it is one line at the top of the well, and a tap anywhere below that
line hit nothing: the field looked ready and would not take the keyboard.
Found on the emulator on 26 Sep 2026, trying to type a card's answer
(ADR-0090); the note editor's body had the same dead ground below the last
line. A widget test that uses `enterText` never sees it, because `enterText`
focuses the field without tapping.
**If you change it:** keep the `GestureDetector` around the well
(`_WritingState._focusWell` in `design/kit.dart`), which focuses the field and
puts the cursor at the end. A tap on the text itself still reaches the text,
because it is deeper and wins the gesture. Held by
`app/test/yours_test.dart::a tap anywhere in a tall field takes the keyboard`,
checked by removing the fix.

### The landscape is in colour, and `tokens.dart` says colour only means a temperature
**Looks like:** `design/scene.dart` breaks ADR-0053 - a blue sky, pink dusk,
slate hills - in the one file that should know better.
**Actually:** ADR-0095 narrowed the rule for the **stage** of this one picture
(sky, ranges, lake, hills, grass), whose colour is the hour on the reader's own
clock. Every **fact** in the scene still carries only a temperature, and the
stage is kept cool and low in chroma - never green - so the trees stay the
brightest things on the land.
**If you change it:** do not let a fact take a stage colour (a lantern's glow is
cream, never amber, for this reason), and do not bring colour for mood anywhere
else without an ADR of its own.

### A test of Today never sees the clouds move
**Looks like:** the scene's drift, falling petals and breathing lanterns are
untested, and a golden cannot show them.
**Actually:** deliberate. The scene moves only under an `Ambient(on: true)`,
which the app installs at its root in `main.dart` and nothing else does - so
every test and the camera get a still picture drawn at its first instant, and
`pumpAndSettle` can settle. A ticker that ran whenever it could would hang
every test that pumps Today.
**If you change it:** keep motion opt-in. `scene_test.dart`'s *what moves*
group installs `Ambient` itself to check the layers and the ticker (I-69).

### The status bar's ground is missing on Today
**This entry described the painted Today, which ADR-0191 took off Today on
6 Dec 2026.** The new Today stands on solid ground under the whole inset
(I-86, which supersedes I-67); see *The paper band is chosen by what is
drawn* below. Kept because the painting's code still compiles for its tests
and the trap returns if it is ever drawn under the clock again.
**Looks like:** the shell's ground under the clock was dropped for one
destination.
**Actually:** Today's hero was a painting that ran up behind the status bar
(ADR-0095), whose top is dark at every hour and whose icons are light over it
(an `AnnotatedRegion` on the hero). The ground returned, faded in, before the
painting's foot reached the bar, so no row ever passed under the clock
without it (I-67).
**If you change it:** the threshold was `SkyTuning.todayHero.height`; move
the hero's height and the ground follows.


### `dart format lib` rewraps files nobody touched
**Looks like:** the tidy thing to run before committing Dart.
**Actually:** much of `app/lib` and `app/test` was formatted by an older
formatter, and the current one rewraps dozens of lines in files unrelated to a
change - on 26 Sep 2026 it did so twice, into eleven and then twenty-five
files. Committed, that is a diff nobody can review and a history nobody can
blame through.
**If you change it:** format only the files you changed, by name
(`dart format lib/sheets/party.dart`), and check `git status` for strays before
committing.

### A party code opened from a link is only put in front of the reader
**Looks like:** `elevenx://join/<code>` should join straight away - the reader
tapped a link, after all.
**Actually:** a link can be opened by anything, and joining shares what a
reader studies with a stranger. So opening the link only fills in *Enter their
code* and looks it up; nothing joins until the reader taps *Study with…* on
the sheet (ADR-0096).
**If you change it:** keep the tap. The link is a convenience for typing, never
consent.

### The Atlas's road-length test reads eight bundles, not all of `content/`
**Looks like:** `districts that share links are drawn near each other` in
`app/test/atlas_test.dart` should measure the whole syllabus, like every other
map test - leaving the new bundles out looks like hiding a regression.
**Actually:** the careers bundle (`roles.json`, 28 Sep 2026) links one
district into nearly every other, and a hub like that lengthens the average
road between districts *whatever* the packing does. A total written against
all of `content/` would fail the day a bundle landed and say nothing about the
algorithm. So the packing is measured on the eight bundles it was calibrated
on (`_measured`), and the bounds about what a reader sees - crossings per road,
ground per place - read everything.
**If you change it:** keep the per-place and per-road bounds on the whole
syllabus; widen `_measured` only after re-measuring the packing on it.

### A new bundle can make an old path download more
**Looks like:** a `requires` edge from a new concept to an old one in another
bundle is just good linking - the content brief even asks for cross-bundle
edges.
**Actually:** a `requires` edge **into** another bundle's concept gives that
concept a new prerequisite, and `pathNeeds` in `tools/build-content-site.cjs`
walks prerequisites across every bundle - so every path the old concept is on
now downloads the new bundle, and whatever that one leans on. On 28 Sep 2026
two such edges in `roles.json` (`incident-response -> postmortem`,
`jtbd -> positioning`) made `diagnosis` pull seven bundles instead of five and
`gtm` three instead of one. `app/test/content_site_test.dart` caught it, by
pinning `diagnosis` at five.
**If you change it:** point `requires` the other way (your concept stands on
theirs), or use `part_of` / `example_of`, which never pull a bundle.
`node tools/check-content.cjs <bundle>` lists every such edge a bundle declares.
UPSC history -> polity is one of these on purpose.

### A nudge alarm is set with `setWindow`, not `setAndAllowWhileIdle`
**Looks like:** `setAndAllowWhileIdle` is the obvious call for a reminder - it
even fires in Doze - and `Nudges.kt` should use it.
**Actually:** it is inexact, and Android gives it a window of about three
quarters of the wait. On the emulator on 4 Oct 2026 a nudge an hour away was
allowed to arrive **46 minutes late** (`adb shell dumpsys alarm` shows the
`window=`), and one eight hours away could arrive six hours late - for a time
the reader chose. Nothing in any test can see it.
**If you change it:** keep the window small and check `dumpsys alarm` on a
device. An exact alarm needs `SCHEDULE_EXACT_ALARM`, which Android 14 denies
by default to apps that are not clocks or calendars (ADR-0103).

### A wrapper that is there only sometimes rebuilds everything inside it
**Looks like:** returning the bare page at rest and `Transform.scale(page)`
under a sheet is the cheap way to make the page recede (`_Receding` in
`shell.dart`).
**Actually:** changing the parent's *type* between frames is a different
subtree to Flutter, so every destination was unmounted and built again each
time a sheet rose - scroll positions, states and saved contexts gone. Nothing
on screen showed it; `shell_test` failed on a stale `BuildContext`.
**If you change it:** keep the same parents at every value (scale 1, radius 0,
`Clip.none` at rest).

### A body's scroll physics are asked for a fling with no finger anywhere
**Looks like:** `ScrollPhysics.createBallisticSimulation` is the release of a
drag, so `_SheetBody` hands it to the sheet.
**Actually:** Flutter also calls it on every layout (`applyNewDimensions` ->
`goBallistic(0)`), so while a sheet was still rising it read the panel's size
mid-layout and could close the sheet. The sheet takes a fling only after a
drag that actually moved it (`_pulling`).

### A test finger with no timestamps has no velocity
**Looks like:** `tester.fling` or `startGesture` + `moveBy` is a flick.
**Actually:** `TestGesture` dates every event at zero unless given a
`timeStamp`, and `fling` over a short distance spreads it into sub-pixel moves
- both read as velocity 0, so a test of "a short hard flick dismisses" passed
or failed for reasons unrelated to the flick. `feel_test.dart`'s `_stroke`
stamps each move.

### Saekhi names a speech recognizer it never uses itself
**Looks like:** `Hearing.kt` is dead weight - a `RecognitionService` that only
forwards to some other recognizer, which Saekhi's own dictation never calls
(`Speech.kt` asks for the on-device recognizer directly).
**Actually:** Android will not list an assistant whose
`voice-interaction-service` names no `recognitionService`, and when the
reader makes Saekhi the assistant Android may make that the phone's default
recognizer. A stub that refused would break voice input in every app that asks
the default.
**If you change it:** removing it takes Saekhi out of the Digital assistant
list with no error anywhere; making it refuse breaks other apps' voice input
for every reader who chose Saekhi.
**See:** ADR-0114 §5.

### The assistant opens the app with `startActivity`, not `startAssistantActivity`
**Looks like:** `Assist.open` ignores the API a `VoiceInteractionSession` has
for exactly this.
**Actually:** `startAssistantActivity` always makes a new task, and a second
`MainActivity` is a second Flutter engine and a second core appending to the
same `ops.jsonl`. A bound `VoiceInteractionService` is one of the services
Android lets start an activity from the background, so the plain call reaches
the existing task, as the tiles do.
**If you change it:** two cores, one log.
**See:** ADR-0114; `Assisting.kt`.

### A screen the assistant read is never put in an intent
**Looks like:** `Assist.handed` is a static string where an intent extra would
do.
**Actually:** `MainActivity` is exported, so any app can send it
`ASSIST_SCREEN`. The lines are left in memory by the session, in the same
process, and taken once; an intent from anywhere else finds nothing to read.
It also keeps a long page clear of Binder's size limit.
**If you change it:** another app can open the review sheet on words it chose.
**See:** ADR-0114 §4.

### A kept page's text is in the log, not beside it
**Looks like:** `CaptureRead` puts tens of kilobytes into an append-only log
whose ops were hundreds of bytes, where ADR-0006 assumed a blob store keyed by
`content_hash`.
**Actually:** no blob store was ever built on any surface, and one would be
state the log cannot rebuild (rule 2), that the backup does not carry
(ADR-0113) and that the export would have to learn. The log holding it is what
lets search, a reading time and related things be folds.
**If you change it:** a page's words stop being found after a reinstall, and a
rebuilt index disagrees with the one it replaced.
**See:** ADR-0115.

### The phone fetches a kept page with no cookie, on purpose
**Looks like:** `fetchPage` should send the browser's session so a page
behind a login reads.
**Actually:** the app has no browser's cookies to send, and must not acquire
them; the page is fetched as a stranger would fetch it, so a login wall comes
back as a login page with nothing to keep, and the link stays a bookmark.
**If you change it:** the phone holds credentials for other people's sites.
**See:** ADR-0115 §4; `app/lib/core/reading.dart`.

### A new file in `crates/*/examples/` marks every compiled core stale
**Looks like:** `core-freshness.cjs` calls both `libbrain.so` stale after an
example was added, though nothing that ships changed.
**Actually:** the fingerprint skips `tests/` and `benches/` and still counts
`examples/`, which reach no `cdylib` either. Rebuilding changes no byte;
`cargo build` finds nothing to do and the re-stamp is honest.
**If you change it:** teaching the tool to skip `examples/` is the right fix
and was left for its own change; until then, rebuild and stamp.
**See:** `tools/core-freshness.cjs` (`coreSources`); found 18 Oct 2026 adding
`crates/wire/examples/finding_again.rs`.

### *at 6* is six in the evening, and only in an intention
**Looks like:** `intentions::bare_hour` guesses, and the date reader refuses a
bare hour, so the two disagree.
**Actually:** in a note, *10:30* may be a ratio and *at 6* a page number, so
the date reader needs am, pm or a 24-hour clock (ADR-0111). An intention is the
reader telling the app when, and a reminder is set for the hour they mean: 1
to 7 is the afternoon, 8 to 11 the morning, 12 noon. Nobody sets a reminder for
three in the morning by saying *at 3*.
**If you change it:** *remind me to call Mum at 6* stops ringing, or rings at
dawn.
**See:** ADR-0116 §2.

### A task taken off the list stops its line being offered
**Looks like:** `Tasks` keeps something about a task after `TaskDropped`
removed it.
**Actually:** the note lines of dropped tasks are kept in `let_go`, so an
intention the reader made into a task and then dropped is not offered back to
them. It is folded from the log, so a rebuild keeps it, and editing the line's
words offers it again. It is the dismissal an intention has, with no op of its
own.
**If you change it:** the task list offers back every line the reader already
said no to.
**See:** ADR-0116 §6; `crates/core/src/projection/tasks.rs`.

### The composer lists `BAND_ORDER`, not `DEFAULT_BANDS`
**Looks like:** two band lists in `shape.rs` that differ by one entry, one of
them redundant.
**Actually:** `DEFAULT_BANDS` is what a reader who never composed Today sees;
`BAND_ORDER` is every band, and it is what *What Today shows* offers. Since
ADR-0117 the Notes band is in the second and not the first: off by default,
one switch away. Iterating `DEFAULT_BANDS` in `composable` would hide the band
from the composer, and nobody could turn it on again.
**If you change it:** a band taken out of the default silently disappears from
the reader's reach.
**See:** ADR-0117 §5; `crates/core/src/projection/shape.rs`.

### `dart format lib` reformats files nobody touched
**Looks like:** formatting the tree after an edit is harmless.
**Actually:** the repository is not formatted with the Dart SDK this machine
has, so `dart format lib` (or `test`) rewrites a few lines in some twenty
files that the change never touched (found 20 Oct 2026). Format only the files
you changed, by name.
**If you change it:** a one-screen change arrives as a forty-file diff, and a
reviewer cannot see what it does.

### `.cargo/config.toml` names Windows linkers, and `| tail` hides the failure
**Looks like:** `cargo build -p brain-ffi --profile mobile --target
aarch64-linux-android` builds the phone's library on any machine with an NDK.
**Actually:** the committed config names the NDK under `C:/Users/...` with
`.cmd` linkers, so on Linux the build fails with *linker not found*. Override
it for the shell instead of editing the file:
`CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER` and
`CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER` pointing at
`toolchains/llvm/prebuilt/linux-x86_64/bin/<target>24-clang`. Worse, piping the
build through `| tail` hands the next command `tail`'s exit status: on 20 Oct
2026 a failed build went on to copy **last week's** `libbrain.so` into
`jniLibs/` and `core-freshness --record` stamped it fresh. Check the export
you added is in the file (`nm -D libbrain.so | grep brain_...`) before
stamping.
**If you change it:** the freshness check, the one thing that looks at the
library, says green over a library missing the new export.
**See:** `docs/runbooks/run-on-android.md`; `tools/core-freshness.cjs`.

### The app will not open after a schema bump, and every check is green
**Looks like:** a fresh APK installs and then shows the failure screen, or
nothing, on every launch. `cargo test`, `flutter test`, `core-freshness` and
CI are all green.
**Actually:** the core's `SCHEMA_VERSION` moved (22 to 23 on 25 Oct 2026, for
`AskingAllowed`) and `expectedSchema` in `app/lib/core/brain.dart` did not, so
`Brain.open` refused its own core. The Dart tests never open a real core, so
none of them could see it.
**Caught by:** `app/test/schema_test.dart` since then, which reads the Rust
constant and compares. Step 8 of the `new-op` skill is still the rule.

### The app shows one roadmap, and the content host is fine
**Looks like:** a release APK opens with only GMAT Quant, though the Atlas
promised many, and the owner asks whether the Cloudflare Worker is broken.
**Actually:** the Worker (`11x`) serves every roadmap; the APK was built
without `--dart-define=BRAIN_CONTENT_URL=...`, so it makes no network
requests and shows only the bundle it ships with (`_seed` in
`app/lib/core/view.dart`). Found 3 Nov 2026: 83 roadmaps online, one on the
phone.
**If you change it:** build with `node tools/build-apk.cjs`, which passes the
content and Horizon addresses every time and refuses a stale core. A bare
`flutter build apk --release` is still a valid offline build, and still shows
one roadmap.

### Brevo's IP blocking is off, and codes come from saekhi.com, not gmail
**Looks like:** a security setting someone forgot to turn back on, and a
sender address that could just be the owner's gmail.
**Actually:** the party host sends sign-in codes from a Cloudflare Worker,
whose outgoing addresses change constantly. With Brevo's *Authorised IPs*
blocking on, every send is refused (`brevo 401 unauthorized`) and nobody can
sign in. A gmail sender is rewritten by Brevo to its own domain and filed as
spam, and saekhi.com's DMARC quarantines mail not signed for saekhi.com, so
saekhi.com is authenticated in Brevo and codes come from `codes@saekhi.com`.
**If you change it:** study-group sign-in stops, silently except for the
`mail` field of the party host's 502 answer.
**See:** ADR-0148, `docs/runbooks/switch-on-the-servers.md` part 4.

### The servers' `wrangler.jsonc` files still hold placeholder ids
**Looks like:** `PASTE-THE-ID-...` in `horizon/`, `connect/` and `party/`
config, as if nothing was ever deployed.
**Actually:** `tools/deploy-hosts.cjs` finds each store by name on every
deploy and writes the id into that checkout's copy only (ADR-0148). Whether
the servers are live is the "Deploy the servers" workflow's last run, not
these files.
**If you change it:** committing an id is harmless; making a second store by
hand is not: the script finds the first by name and the second sits unused.
**See:** ADR-0148.

### saekhi.com's "What's on your plate?" box fails under `npm run dev`
**Looks like:** the footer box says *Saekhi's reader didn't load* and the
dev server answers 500 for `/brain/brain.js`.
**Actually:** the box runs the core's own `intentionRead` in the browser from
`website/public/brain/` - a copy of the extension's WASM build, committed so
the site can be built without Rust. Vite's dev server refuses to load a script
from `public/` as a module; the built site serves it as a plain file. Try the
box with `npm run build && npx vite preview`.
**If you change it:** do not move the reader into `src/` to make dev work -
Vite would bundle 2.2 MB into the page. The copy goes stale like the phone's
`libbrain.so`: after a change to `crates/wire/src/intentions.rs`, rebuild the
extension's `vendor/brain` (`extension/README.md`) and copy `brain.js`,
`brain_bg.wasm` and `brain_bg.wasm.built-from` over it.
**See:** `website/README.md`, dec-site-landscape in `docs/memory/graph.json`.

### The app declares `ACCESS_LOCAL_NETWORK` and never asks for it
**Looks like:** the local network is handled - the permission is in
`AndroidManifest.xml`, so pairing and catching up will keep working.
**Actually:** that is true only while the app targets API 36. Below 37 an app
holding `INTERNET` has local network access granted implicitly. **Android 17
(API 37) makes `ACCESS_LOCAL_NETWORK` a runtime permission** for apps that
target it, in the Nearby devices group, and blocks the local network until the
reader allows it. The app requests nothing at runtime. The target is not
written in this repo: `build.gradle.kts` says `flutter.targetSdkVersion`, which
is 36 today, so **a Flutter upgrade alone can move the app to 37**. Google
also says not to request the permission before targeting 37.
**If you change it:** moving to 37 without a request in context - before *Show
my code* and *Join a device* - makes the listener and the caller fail with
nothing on screen saying why. Pairing would look broken on every Android 17
phone and work on every older one.
**See:** ADR-0190 "What is not proven",
<https://developer.android.com/privacy-and-security/local-network-permission>,
`app/android/app/src/main/AndroidManifest.xml`.

### The eight-character code changes and the pairing does not
**Looks like:** a pairing that broke - the code on the screen is not the one
typed last week, so the devices must have to pair again.
**Actually:** the code is an **address**: the IPv4 address, which of eight
ports, and a typo check. It changes whenever the network hands out a new
address. The pairing is the pinned key, which never changes. *Type its new
code* re-addresses the device and keeps its key and its cursors. It is
offered when the device has no address yet, or when the last catch-up may not
have reached it at all (`Peer.unreachable` in `core/link.dart`): nothing
answered - no socket, no reply in time (`_unanswered`) - or, for a device
reached before, what answered did not know this device's key (403) or sent
what did not open (`_strange`). A network that changes can hand the old
address to something else, so that 403 says both ways out: *"Something at the
phone's address does not know this device. If its code has changed, type the
new one. If it forgot this device, forget it here and pair the two again."*
An older build's held sentence (`Peer.waiting`), a full disk or a busy device
came from the device itself, so none of them offers it. (The extension has no
such button yet: it forgets the phone and pairs again, which costs a second
look at the digits and nothing else.)
**If you change it:** making a new code mean a new pairing asks people to
compare digits on every network, and drops two cursors each time. Making the
code a secret is wrong too: it carries nothing worth keeping. Offering a new
code after any failed catch-up - it once followed `Peer.why` - sends a reader
to retype a code that is fine, when the other device is asking for an update
or for its own *They match*. Offering it only when nothing answered - as it
briefly did on 5 Dec 2026 - hides it from the reader whose old address now
answers for another device, and sends them to forget and pair again.
**See:** ADR-0069 §1, ADR-0190 §7, `app/lib/core/link.dart`,
`app/test/link_test.dart::what is held for an update is kept apart from why a
catch-up failed, and only a try that may not have reached the device asks for
a new code`, `app/test/link_core_test.dart::a device reached before that no
longer knows this one is offered a new code, and both remedies are said`,
`app/test/devices_test.dart::a device reached before that refuses this one
offers its new code, and says both ways out`.

### A 10.x address is private and still never shown in the code
**Looks like:** `pick_address` throws away a perfectly good private address,
and the list of names it refuses (`rmnet`, `ccmni`, `pdp`, `ppp`, `tun`, `v4-`,
`clat`, `dummy`, `wwan`) looks arbitrary.
**Actually:** a phone sharing its hotspot with mobile data on has two
addresses: its hotspot address, and the carrier interface's, which is often a
10.x address on `rmnet` (Qualcomm) or `ccmni` (MediaTek). Nothing on the
hotspot can reach the carrier's. The app used to take the first private
address it found, which could be exactly that one. The picker now ranks the
hotspot first and never shows a carrier, VPN, 464XLAT or dummy interface.
**If you change it:** the commonest way two students meet - one phone's
hotspot, mobile data on - shows a code nobody can reach, and the other phone
says "Could not reach the phone" with nothing wrong in sight. The interface
names are from Android phones we have not run on; a real phone may name its
hotspot differently.
**See:** ADR-0190 §9, `crates/link/src/lib.rs` (`pick_address`),
`link::tests::the_hotspot_address_is_shown_before_the_carriers`.

### The link refuses ops that would decode perfectly well
**Looks like:** over-caution. A newer device's ops decode fine on an older
build, so `take` refusing a newer answer that carries ops, and `answer`
taking nothing from a newer caller, looks like breaking a sync that would work.
**Actually:** the link gates on the **schema number** each page carries, never
on whether a page decoded. A widening step adds fields with
`#[serde(default)]` (ADR-0014), so a newer op often decodes on an older build
with the new field silently dropped. Merged, then passed on to a third device,
the field is gone for good: ops are never rewritten. So an older build takes
nothing from a newer one, and a newer one brings older ops forward with
`migrate` before taking them. The core says which side needs an update
(`held`, `say`).
**If you change it:** a field one phone wrote is lost on the reader's other
phone, and from every device it syncs with after, with no error anywhere.
**See:** ADR-0190 §3, I-85, `crates/wire/src/link.rs`.

### The link's pairing label still says `v1` in link v2
**Looks like:** a label nobody updated - `PROTOCOL` is
`constellation/link/v1` in a crate that speaks v2.
**Actually:** `PROTOCOL` feeds the code's check bits, the commitment, the six
digits and the HKDF salt of both keys. None of that changed in v2. What
changed is what an exchange is bound to, and that has its own label,
`EXCHANGE` (`constellation/link/v2/exchange`). So a v1 body still fails on a
v2 device: it does not open.
**If you change it:** every code, every six digits and both keys of every
device already paired change. A browser paired in September stops opening
anything and has to pair again for no reason the reader can see.
**See:** ADR-0190, `crates/link/src/lib.rs`,
`link::tests::what_was_paired_before_v2_still_reads_and_keeps_its_keys`.

### The browser catches up on its own, and two apps wait for a tap
**Looks like:** two rules for one link. The extension reaches the phone every
fifteen minutes and after a save; two phones move nothing until the reader
taps *Catch up*.
**Actually:** both are decided. The owner's rule of 4 Oct 2026 is "notify,
then tap to sync - nothing moves without the tap", and ADR-0190 applies it
between two apps. The browser's own reach is from September, before that rule,
and it is what a reader pairs a browser for; ADR-0190 keeps it and leaves
changing it to the owner.
**If you change it:** a timer between two apps breaks the owner's rule. Taking
the browser's away means nothing saved in the browser reaches the phone until
somebody remembers to press a button.
**See:** ADR-0190 §7, `extension/src/background.js` (`REACH_EVERY_MINUTES`),
`app/lib/core/link.dart`.

### *They match* on the showing side takes the digits it drew
**Looks like:** ceremony. `LinkListener.confirm` takes the digits and the key
the sheet drew, when the listener already holds what is pending.
**Actually:** a tap is handled against the last frame drawn. Another device
can say hello between the frame that showed the digits and the reader's
finger, and `_hello` replaces what is pending without asking. Pinning
whatever is pending then would pin a device whose digits nobody compared, and
it could ask for the whole record. So `confirm` pins only when the pending
key and the digits on screen are the ones the row was drawn with, and says
whether it pinned; the sheet then says *"Nothing was paired: a device asked
again as you tapped. Check the digits once more."*
**If you change it:** back to a bare `confirm()`, and a stranger who times a
hello well is pinned as one of the reader's own devices.
**See:** ADR-0190 §2, I-51, `app/lib/core/link.dart` (`confirm`),
`app/test/link_core_test.dart::They match pins only the device whose digits
the reader saw, never one that said hello after`.

### The listener refuses before it reads, reads at most 64 MiB, and four at once, two per address
**Looks like:** checks in the wrong place. `_handle` turns away an unknown
path, a hello or reveal while the code is hidden, and an exchange from an
unpinned key before reading the body, then `_hello` and `_exchange` check the
same things again. And `linkBodyCap` refuses a request no real page comes
near, `linkBodiesAtOnce` (4) turns away a fifth caller as "busy",
`linkBodiesPerAddress` (2) turns away a third at once from one address, and a
body gets only `linkPatience` (30 seconds) to arrive - as does an answer to a
device that stopped acknowledging.
**Actually:** the listener runs whenever the app is open, and anything on the
same Wi-Fi can dial it. A body read before any gate, with no cap, is memory a
stranger chooses. So the gates run first, and each step checks again once the
body is in, because the code can be hidden or a device forgotten while it
arrives. A declared length past the cap gets 413 unread; a chunked body is
counted as it comes and refused the moment it passes. The gate alone does not
bound memory: an exchange passes it with any pinned key, and a key travels in
a header anyone on the Wi-Fi can see. So past four bodies a call gets 503
before a byte is read, and past two from one address too, so that one device
dripping bytes cannot hold all four places. Two, not one: the rule counts
addresses, and the browser and the app on one laptop are two callers at one
address, each waiting for its last answer before it sends again. And a body
that stops short of the length it declared is let go at the deadline with a
408 rather than held for as long as the sender keeps the socket open; an
answer to a device that left the Wi-Fi is given up at the same deadline, not
when the network gives up minutes later. A v1 body is dropped, not drained, for the same
reason: a drain has no deadline. **The body is listened to and dropped, never
cancelled**: dart:io waits to drain a body nobody listened to before it
writes the answer, and cancelling it closes the connection before any answer
goes out.
**If you change it:** reading first lets one device on a café's Wi-Fi grow the
app's memory until Android kills it, and so does lifting the count or the
deadline: each body held is up to 64 MiB and is copied more than once on its
way into the core. Dropping the per-address rule lets that one device lock
the reader's own devices out by sending slowly; making it one tells the
browser it is busy whenever the app on the same laptop is catching up.
Cancelling instead of dropping turns every refusal into a reset connection,
which the other device reads as "could not reach".
**See:** ADR-0190 §8, `app/lib/core/link.dart` (`_handle`, `_read`,
`_refuse`), `app/test/link_core_test.dart::the listener refuses before
reading: a path it does not have, a hello while the code is hidden, and an
exchange from a key it never pinned`, `::a body past the cap is refused,
whether its length is declared or it arrives in chunks`, `::a body that stops
short of the length it declared is let go at the read deadline`, `::no more
bodies are read at once than the cap: the next is refused unread, and a place
comes back once a body is let go`, `::one address is read at most two bodies
at a time, so a slow sender cannot hold every place`.

### A full disk stops the core, as a panic does
**Looks like:** an overreaction. One write failed - the disk was full - and
the whole handle refuses everything after, so the app reopens the core. And
`Brain::failed` stops a handle for any error at all, as long as the op count
moved, even on a `brain_new` handle that has no file to fall behind.
**Actually:** the core merges a page into memory and then writes it, and
`FileLog::store` counts each op as held before it writes it. After a failed
write, memory holds ops the file does not. A retry finds them already held,
takes nothing, writes nothing, and hands back cursors that skip them; once the
app closes they are gone. So `Brain::persist` poisons the handle and lets go
of its file at once, and the surface opens a new one, which replays only what
reached the file. The rule is wider than the write: an error tells the caller
nothing was kept, so any call whose session took ops before it failed leaves
memory ahead of what the caller holds - a `brain_new` caller keeps the log
itself. `answering()` and `brain_load` note the op count before the body runs
and poison through `Brain::failed` if it moved. A stored log refused part way
through `brain_load` (two ops claiming one position) is the real case; a
failure that took nothing leaves the handle usable. The link then calls
`onChanged`, and the view asks for a frame and reopens the core on it rather
than at the reader's next tap, and the cursors it kept ask for those ops
again. The extension marks the brain dead: see *The extension's `putOp`
adds*, below.
**If you change it:** carrying on after the error, or "retrying the write" from
the same store, which writes nothing because the ops already count as held,
loses a page for good while every cursor says it arrived. A half-loaded
handle that carries on mints its next op at a position the rest of the
caller's log already uses.
**See:** ADR-0190 §4, ADR-0084, I-85, `crates/ffi/src/lib.rs` (`persist`,
`failed`),
`ffi::a_take_that_could_not_be_written_is_asked_for_again_rather_than_skipped`,
`ffi::a_load_refused_part_way_stops_the_handle_and_one_refused_at_the_start_does_not`.

### A full disk reopens the core every time, and a panic only once
**Looks like:** two rules for one stop. `_reopen` in `core/view.dart` counts a
panic and ends on the failure screen at the second, but reopens after a
failed write as often as it happens. And the app tells the two apart by
looking for words at the end of the core's error.
**Actually:** a panic that comes back is a log that leads the core into it on
every replay, and reopening again would be a loop that looks like a frozen
app. A write that fails again is a disk that is still full: the new handle
works until the next write. Only `Brain::persist`'s error ends *"replays what
reached the file"*, so `Brain` keeps the first stop's words that do
(`BrainPoisoned.unwritten`); every later call on that handle gets a sentence
that fits a panic too. `os error 28` in them is ENOSPC, worded as *out of
space*. The reader's own act is said to be not kept at the foot of the
screen, through `unkept` and the shell's `say` (`_Unkept` in `main.dart`),
because the host sits above the shell. Two things keep it from going round:
the boot after a failed write starts nothing that writes on its own (taps
from the notification shade, the party's sync - `_boot`'s `quiet`), and a
reread writes nothing, so on a disk that stays full every reopen comes from
something somebody did. Any other failure after taking ops says "replays the
log" and counts as a panic.
**If you change it:** rewording `persist`'s error turns every full disk back
into a panic: the first reopens the core without a word to the reader, and
the second ends the run on a screen that speaks of the core and not the
disk. Starting the shade's taps or the
party's sync after a failed write makes a disk that stays full reopen the
core over and over with nobody touching anything.
**See:** ADR-0190 §4, ADR-0084, `app/lib/core/view.dart` (`_reopen`,
`_boot`), `app/lib/core/brain.dart` (`_unwrittenMark`),
`app/test/walk_full_disk_test.dart::a write a full disk refuses is said to be
not kept, and the app goes on each time rather than stopping`,
`app/test/link_test.dart::a stopped core says whether a write stopped it, and
whether for want of space`.

### The extension's `putOp` adds, and a brain let go writes nothing more
**Looks like:** fragility. `put` was idempotent - a retry after a crash
rewrote the same op - and now `putOp` uses `add`, which fails on a position
already on disk. And every writer in `background.js` asks `alive(brain)`
before it appends or writes, as if a brain could die under it.
**Actually:** it can. A write that fails, or a `linkTake` or `import` that
throws after the brain's head moved (`changing`), lets that brain go
(`letGo`): it may hold an op the disk does not. Dropping it from the cache
alone left it working for every handler already holding it - a save between
two writes, a review - while the next wake made a second brain from the disk.
Two brains hand out the same positions, and the disk is keyed by position, so
`put` let one op silently replace the other: the overwrite that once ate this
log. So a brain let go is marked, and a handler that finds it so says *"a
save just before this one failed, so this was not kept. Try again."* Every op
written here was just committed at a fresh position, and nothing writes an op
twice, so `add` refuses only a collision, out loud (*another change already
holds place N in this browser's log*).
**If you change it:** back to `put`, and the next collision deletes an op with
no error anywhere. Dropping the `alive` checks brings back two live brains
after any failed write.
**See:** ADR-0190 §4, I-85, `extension/src/background.js` (`letGo`, `alive`,
`keepOps`, `changing`), `extension/src/lib/db.js` (`putOp`),
`extension/test/worker.cjs` ("no op on disk was overwritten", "a second op at
a position already on disk is refused, in words").

### The browser never shows what the phone said
**Looks like:** throwing away help. The phone's listener answers each refusal
with a sentence saying what to do, and `refusal` in `background.js` words
every status itself, down to *"The phone answered 400."*, matching the body
only to tell a full disk apart.
**Actually:** the phone's sentences are written for whichever device called
it, so *this device* reads as the browser, and a 400 once carried a Dart
exception's text. The browser words each status for itself: a 423 is *"The
phone is not showing its code. On it, open You, then Your devices, and tap
Show my code."*, a 403 to a reveal is another device asking at the same
moment, a 408 a phone that gave up waiting, a 503 *"The phone could not
answer just now. Try again in a moment."* - unless its body is the phone's
fixed full-disk sentence, which becomes *"The phone is out of space. Free
some space on it, then try again."*, since the phone's own screen says
nothing about a call it was not looking at - and anything else the bare
number. The listener no longer sends exception text either: a stopped core is
a 503 in plain words, a slow body a 408, the two core refusals a caller words
(a call that did not open, ops it could not read) fixed words of the
listener's own, and anything else *"that call could not be read"*.
**If you change it:** passing the body through again shows a reader the
phone's words about itself, and on a bad day an exception's type name and a
character position.
**See:** ADR-0190 §8, `extension/src/background.js` (`refusal`),
`app/lib/core/link.dart` (`_handle`), `extension/test/worker.cjs` ("a phone
not showing its code says where Show my code is on the phone", "a 400 to a
hello is the bare number, never the phone's exception text", "a phone out of
space says so, in the browser's words"), `app/test/link_core_test.dart::a
listener that cannot write what came answers 503 in plain words, asks to be
replaced, and moves no cursor`, `::a call that opens but is not a page of ops
is refused in plain words, without the parser's`.

### A catch-up checks when the pin was made, not only the key
**Looks like:** a needless second check. The key says which device it is, so
`catchUp` comparing the pin's `at`, `LinkKeeper.update` refusing a row whose
`at` differs, and the extension's `stillPaired` comparing a `pairing` mark
look like belt and braces.
**Actually:** the reader can forget a device and pair the same one again
while a catch-up waits on it. The key is the same; the pin is new, and its
cursors start from nothing. A run that checked the key alone wrote over the
new pin: in the app its whole row - cursors, address, name, when it was
pinned - and in the extension its cursors. So the pin is told apart by when
it was made (`Peer.at` in the app; in the extension a fresh `pairing` mark at
every *They match*, with a phone pinned before the mark counting as one
pairing), and the old run stops: *"That device was paired again part way
through. Tap Catch up to start over."* in the app, *"This phone was paired
again while this try ran, so the try stopped."* in the browser.
**If you change it:** nothing is lost - the old cursors are still positions
both logs hold - but the new pin carries the old run's cursors, not the fresh
start the reader paired again for.
**See:** ADR-0190 §6, I-51, `app/lib/core/link.dart` (`catchUp`,
`LinkKeeper.update`), `extension/src/background.js` (`stillPaired`),
`app/test/link_core_test.dart::pairing a device again while a page is out
leaves the new pin as it was made, and takes nothing`,
`app/test/link_test.dart::a row from a pin forgotten and made again is not
written over the new one`, `extension/test/worker.cjs` ("a phone forgotten and
paired again while a reach waits keeps the new pairing as it was pinned").

### The paper band is chosen by what is drawn, not by the destination
**Looks like:** a roundabout way to say "Today". `Shell.paper` is a set of
destinations that `main.dart` fills with `{Dest.today}` only once the reader
has started and is not arriving; the shell could test `_current == Dest.today`.
**Actually:** day one runs under `Dest.today` too, in the old look. Tested by
name, the new look's warm paper band stood across the top of the first
screen a reader ever sees, over a page drawn in the old palette (the camera
found it, 6 Dec 2026). The band belongs to the screen drawn, so the app says
which screens those are.
**If you change it:** when Path or You converts, add it to the set in
`main.dart`; nothing in the shell changes.
**See:** ADR-0191, I-86, `app/lib/shell/shell.dart` (`paper`),
`app/test/shell_test.dart::on Today nothing sits under the clock: solid
ground, scrolled or not (I-86)`.

### The day's sentence is not one Text
**Looks like:** `find.text(said)` should find the day's sentence on Today.
**Actually:** `SayLine` draws each word as its own widget, so a rewrite can
move the words both sentences share and fade only the ones that change
(ADR-0191). No single `Text` holds the sentence. Find it by
`find.bySemanticsLabel` (the line carries the whole sentence as its label) or,
in a walk, by `Walk.said`, which reads `SayLine.text`.
**If you change it:** a test that waits for `find.text` of a sentence waits
for ever; a rewrite drawn as one `Text` cross-fades the whole line instead of
the words that changed.
**See:** `app/lib/design/paper/say.dart`, `app/test/walk.dart` (`said`).

### A walk test's day depends on the hour it runs
**Looks like:** the walks should reach review from Today's Start, as the
reader does.
**Actually:** the walks run the real core on the real clock. What Today says
and whether Start is under it depends on the hour: after the last thing of
the day the core's lead stands, and before it a block's row does. A walk that
tapped Start passed in the morning and failed at night. They reach review
through *+ Ask*, by typing "review" and opening the Review door, which is the
same at every hour.
**If you change it:** a walk that depends on Today's rows needs its own
pinned clock first; the walk harness has none.
**See:** `app/test/walk_exam_test.dart`, `app/test/walk_test.dart`.

### `SettingsHost` reads `initial` once
**Looks like:** pumping the same tree with a different `initial` should
change the settings.
**Actually:** `SettingsHost` is the settings' owner. It reads `initial` when
its state is made and from then on holds what the reader chose, as an owner
must - a rebuild from above with the old value would otherwise undo a tap. A
test that pumps a second time with new settings keeps the first ones.
**If you change it:** key the host (`ValueKey(settings)`) in the test so a
new `initial` makes a new host, as `your_day_test.dart`'s `_pump` does.
**See:** `app/lib/shell/prefs.dart` (`SettingsHost`),
`app/test/your_day_test.dart`.

### The + Ask sheet's stage is stretched to the sheet's width
**Looks like:** a needless `SizedBox(width: double.infinity)` around the
current child of the sheet's `AnimatedSwitcher`.
**Actually:** `AnimatedSwitcher`'s stack centres a child narrower than itself.
A reading - a title, a line and one button - is narrower than the field
above it, so it stood in the middle of the sheet instead of at its left edge
(the camera found it, 6 Dec 2026).
**If you change it:** the reading drifts to the centre; the old stage, which
is `Positioned` left and right, does not.
**See:** `app/lib/sheets/plus.dart` (`layoutBuilder`).

### The bar spaces its two halves instead of using a `Spacer`
**Looks like:** `MainAxisAlignment.spaceBetween` where a `Spacer` between the
tabs and the + Ask key would read more plainly.
**Actually:** the tabs sit in a `Flexible` so they can shrink at 200% on a
360pt phone. A `Flexible` and a `Spacer` share the free room by flex, one to
one, so the tabs got half the width they could have had and their words were
cut. With `spaceBetween` the tabs take what they need and the key keeps its
own; past that the tabs scale down whole (`FittedBox`), and the key drops its
word and keeps the plus.
**If you change it:** `shell_test.dart`'s *at 200% on a 360-point phone the
bar keeps every word* fails.
**See:** `app/lib/shell/bar.dart`.

### A tick with nothing to do has no label
**Looks like:** a `PenTick` that a screen reader skips.
**Actually:** a tick on a row that cannot be ticked (review, a break, a
class not yet begun) is a picture of the row's state, and the row's own label
already says it: *done*, *now*, the kind and the time. Labelled, it merged
into the row as a second, separate phrase and the row was read twice.
**If you change it:** `your_day_test.dart`'s label tests fail with the row's
words doubled.
**See:** `app/lib/design/paper/kit.dart` (`PenTick`).

### A class has no tick until it begins
**Looks like:** a missing tick. Every other class row on Today has a circle
to press; one later today has none, and its sheet has no *I was there*.
**Actually:** a mark made before a class is not attendance, and the core
counts a mark for the class it follows (`day::earlier`). A class ticked at 10
for 3 o'clock was written as attended, then shown unticked, then asked
*"Did you go?"* at 4 - and a second tick counted the one class twice. So
`Block::tick` takes the clock and gives a class no tick before it starts,
and the sheet offers its buttons only where the core gave a tick. A course
that meets twice in a day keeps each class's own mark: the life projection
keeps the last few mark times per course (`recent_marks`), and a mark
belongs to the class whose start it follows, up to the next one's.
**If you change it:** `day.rs::a_class_cannot_be_marked_before_it_begins`,
`::a_course_that_meets_twice_in_a_day_keeps_each_classs_own_mark` and
`your_day_test.dart`'s *a class not begun offers no mark* fail.
**See:** ADR-0191, `crates/core/src/day.rs` (`tick`, `earlier`),
`app/lib/sheets/block.dart`.

### A row from earlier today opens without its buttons
**Looks like:** the item sheet forgot its buttons for the gym logged this
morning, a marked class or a done task.
**Actually:** those rows already stand. Their buttons wrote the op again -
a second `ExerciseLogged`, a class counted twice, a task's Undo marking it
not done. A row that is `done` or `marked` opens to read; its tick on Today
is where a done task is taken back.
**If you change it:** `your_day_test.dart`'s *a row that stands writes
nothing again* fails.
**See:** `app/lib/sheets/block.dart` (`mark`, `_stands`).

### Work hours are not a block, and not a busy stretch, on purpose
**Looks like:** a missing kind. Classes, the gym and calendar times are all
blocks of the day, and work - the biggest thing in a working day - is not
one. `Plan.work_hours` is a list of stretches beside the blocks, Today draws
it as a line, and `busy::windows` never sees it.
**Actually:** a `Work` block would break three things at once. The `covered`
check in `day::plan` would drop every meeting inside it; the now row would
show *Work* over the meeting actually on; and `busy::windows` would make
nine hours a day a stretch in which message notifications are read, which
ADR-0182 does not allow without its own ADR. As a stretch, work keeps out
only what Saekhi picks the time of - review, learn, an early task,
practice, the gym - and never what is owed today or a time the reader chose
(a chosen task, a routine hour inside work, a lunchtime gym window). Study
with no hour of its own waits for the end of the day's last stretch; a
night shift running past bed has no "after" today, so study goes around it.
**If you change it:** `day.rs::study_waits_until_work_ends`,
`::a_task_due_today_may_be_placed_inside_work_hours`,
`::a_routine_hour_inside_work_hours_is_kept_for_lunchtime_study` and
`tests/work_day.rs::work_hours_are_not_a_busy_stretch_for_messages` fail.
**See:** ADR-0192, `crates/core/src/day.rs` (`WorkStretch`, `plan`),
`crates/core/src/life.rs` (`work_stretches`, `work_around_gym`).

### The APK handed over by hand has no notification listener and no SEND_SMS, on purpose
**Looks like:** a broken build. `app-arm64-v8a-release-sideload.apk` has no
`MessageWatch` service and does not declare SEND_SMS, and Settings says busy
replies and *Send texts for me* are *Not in this test build*, though the
code, the core's consent and every test are all there.
**Actually:** Play Protect in India refuses an app installed from a browser,
a chat app or a file manager when its manifest declares notification access
(one of four permissions Google names: RECEIVE_SMS, READ_SMS, notification
access, Accessibility), with no button to install anyway. It reads the
manifest **at install**, before the app runs, so no prompt the app shows can
get round it - an app from the Play Store is not refused, which is how other
apps that read notifications reach phones. The owner hit it on 7 Dec 2026;
every APK since ADR-0182 (15 Nov) probably did. So `node tools/build-apk.cjs
--no-message-watch` merges `app/android/app/src/sideload/AndroidManifest.xml`
(`tools:node="remove"`) into the release build only, and reads the built
manifest back with `aapt2`. A plain `flutter build apk`, CI and the Play
bundle are the whole app.
**SEND_SMS went too, on 8 Dec 2026**: the 7 Dec test APK - no listener,
none of the other three - was refused on the owner's phone with the same
words (*This app can request access to sensitive data*). SEND_SMS was its
one SMS permission left, and one developer whose app had only that one
reports the block gone once it went. Google's page (developers.google.com,
*warning-dev-guidance*) still names only the four, so this is the likeliest
cause, not a proven one. If a test APK without it is still refused, the next
suspect is the phone's assistant (ADR-0114): `--no-assistant` builds
`app-arm64-v8a-release-sideload-no-assistant.apk` without its three services
(`src/sideload-no-assistant`), and Settings then leaves out *Make Saekhi
your assistant* because `assistantHeld` answers null. The debug signing key
is unlikely - the environment's keystore is dated 12 Nov. The ways round
are `adb install` over USB (`docs/runbooks/run-on-android.md`), Play
internal testing, or *Scan apps with Play Protect* off for the one install.
**If you change it:** `build-apk.cjs` refuses a test APK that still
declares the listener, SEND_SMS, RECEIVE_SMS, READ_SMS or an accessibility
service, and a full APK that lost the listener or SEND_SMS;
`while_busy_test.dart`'s *a build without the listener or SMS says so* fails
if `Messaging.listener` or `Messaging.texts` stops reading the phone's
answer. Adding any of those to the main manifest brings the block back for
every test APK - add it to the sideload manifest's removals too, or the
owner cannot install.

### `build-apk.cjs` can fail before it builds, and the last APK is still there
**Looks like:** the build finished - it printed the `flutter build apk`
line, the shell said exit 0, and an APK sat at the path it names.
**Actually:** on 9 Dec 2026 `flutter` was not on PATH in the shell that ran
it, so `spawnSync` failed at once; the script's own exit code was lost in a
`| tail`, and the APK at that path was the one from two hours before. It was
sent to the owner as the new build, without the change it was meant to
carry. The script now says *flutter did not start* and refuses an output
older than the build. Run it with flutter on PATH
(`export PATH=/root/sdk/flutter/bin:$PATH`) and never through a pipe that
hides its exit code; check the APK's time against the commit before sending.
**See:** `tools/build-apk.cjs` (`started`).
**See:** `feat-sideload-apk` in `docs/memory/graph.json`, ADR-0182,
`app/android/app/build.gradle.kts`, `Messages.kt` (`listener`, `texts`).

### A deadline said to Ask has no reminder time, on purpose
**Looks like:** a lost field. *"Submit the form by Friday"* becomes a task
with `due` set and `planned` empty, while *"call the bank Wednesday"* gets
`planned` at nine, and Ask's reading still shows a time for both.
**Actually:** since ADR-0193 an empty `planned` beside a `due` is what asks
the core for the two derived rings - 20:00 the evening before, moved past
today's blocks and work, and 9:00 or waking on the day (`deadline_reminders`
in `day.rs`). A `planned` time means the reader's own ring and stops both.
Writing `planned` for a deadline again (in `Intention::reminder`, a Keep, or
a sheet) quietly takes the evening ring away from every such task.
Two gaps are known and left: Ask's reading (`IntentionDto.planned_ms`)
still names only the morning ring, *Reminds you Fri 9:00 am*, as ADR-0193
§6 keeps it - true, but silent about the evening one; and a due row's
*Reminders ...* line is read from every nudge, while the phone sets at most
56 alarms (ADR-0189), so in a week of more than 56 a far deadline's line can
promise a ring that is not set.
**If you change it:** `a_deadline_said_to_ask_is_reminded_the_evening_before_and_the_morning_of`
(`crates/wire/tests/said_to_do.rs`) and
`a_deadline_with_its_own_reminder_is_not_reminded_twice` (`day.rs`) fail.
**See:** ADR-0193, `dec-deadline-reminders` in `docs/memory/graph.json`.

### Every rewrite of a task has to send its reply source back
**Looks like:** a long, repetitive `setTask(...)` call. Later on the list,
the undo of a drop and the notification's Later (`core/inbox.dart`,
`sheets/tasks.dart`) each pass `reply: row.reply` beside the title, the dates
and the note.
**Actually:** `TaskSet` is the whole task and supersedes the last one
(ADR-0103). A rewrite that leaves `reply` out writes a task with no source,
and the person turns into homework: it loses its name on Today, is placed
in the day, and gets the deadline rings (ADR-0194). Nothing fails - the row
just moves groups.
**If you change it:** `Later from the notification keeps the person`
(`app/test/get_back_core_test.dart`) fails for the notification path; the
list's Later and undo have no test of their own, so add one if you add a
fourth rewrite.
**See:** ADR-0194, `TaskReply` in `app/lib/core/answers.dart`.

### A reply's ring counts the stretches already over
**Looks like:** a needless second list. `day.rs` builds the class, gym and
calendar stretches for `get_back::aim` from `known.fixed` and
`signals.busy`, when the plan's own `blocks` hold the same stretches.
**Actually:** `blocks` holds only what is still ahead (`end > now_ms`), and
a ring is worked out again on every plan. Built from `blocks`, a person
added at 10:15 in a 9-11 class rang at 11:00 *Class is over*, and the plan
at 11:05 - with no class left - aimed them at 11:15 *Added an hour ago* and
rang again.
**If you change it:** `a_ring_for_someone_added_in_class_stays_put_once_class_is_over`
(`day.rs`) fails.
**See:** ADR-0194 §4.

### *Get back to work* is not a person
**Looks like:** a long, arbitrary list. `NOT_A_PERSON` in `intentions.rs`
holds pronouns, *work*, *gym*, *feedback*, *invite* and more, and a word in
*-ing* is never a name.
**Actually:** names are typed in lower case on a phone (*reply to aman*),
so a capital cannot tell *get back to Mom* from *get back to work*. Every
word left off the list becomes a person on Today: *Get back to Work*, never
placed, with a ring an hour later. A line in a note is never read as a
person at all (`read_as(.., false)`): its task's source is the note.
**If you change it:** `a_reply_to_a_thing_is_not_a_person` and
`a_reply_in_a_note_keeps_its_words` (`intentions.rs`) fail.
**See:** ADR-0194 §5.

### A person to get back to has no message text, on purpose
**Looks like:** a missing field. *Reply later* on a caught message keeps who
and which app, the sheet says *Wrote on WhatsApp at 9:40 am*, and the words
they wrote are nowhere.
**Actually:** ADR-0182 keeps message text on the phone for a day and never
in the log; `TaskSource::Reply` has no field for it so a person to get back
to cannot carry one forward. Adding the words - or a summary of them - is a
new ADR, and needs the same yes as reading them did.
**If you change it:** I-88 in `docs/invariants.md`.
**See:** ADR-0194 (*Options considered*: keep the message words too), ADR-0182.

### A sheet over a sheet draws its scrim clear
**Looks like:** a missing shade. Money is open, *Add* opens a spend over it,
and the spend's scrim is fully transparent - the page is no darker than
under Money alone.
**Actually:** the page darkens once, however deep (ADR-0198 §2). Each sheet
asks `UnderSheet.dimmedOf` whether a sheet under it has already laid its
shade; if so its scrim is drawn clear but is still the *Dismiss* button
(I-48). Before this, two grown sheets laid two full-window shades and a
three-deep stack (note, card, Your own AI) went nearly black.
`_dimmedUnder` in `shell/shell.dart` walks **down** from the sheet to the
first thing drawn over the page, and three cases were each wrong once
(the 7 Dec review):
- **a room stops the walk** - it gives a `SheetHandle` with `dims: false`
  and covers the shade under it. Looking at every sheet below, a sheet
  opened from Settings over *Needs you* found *Needs you*'s shade and sat on
  the bright room with none;
- **a sheet already leaving is skipped** - its shade is fading, so one opened
  in the same tap (the kept page's *Remind me later*) lays its own.
  Counted, the page brightened and the shade snapped back a frame after;
- **a pane is skipped only while the window is two panes wide** - `paned`
  stays set when a fold closes, and the old pane then draws a scrim like
  any sheet, so the flag alone let the sheet over it lay a second.
**If you change it:** I-90 - `grow_test.dart`'s *darkens the page once*,
*still darkens it*, *lays its own shade* and *when the fold closes* tests
fail.
**See:** ADR-0198.

### A grown sheet on its way home ignores every tap
**Looks like:** `IgnorePointer(ignoring: _closing)` around everything in a
grown sheet, and a `setState` in `_close` for a flag nothing else draws.
**Actually:** the close spring takes a few hundred milliseconds, and the
sheet is on screen and hittable all that time. *Log it* tapped twice wrote
two spends; *Done* then *Take it off To do* wrote both. Forms and lists
have no write-once latch of their own (`PickerSheet` does, `_picked`), so
the sheet stops answering instead, for every template at once. The scrim
still takes a tap, which `_close` turns away.
**If you change it:** `grow_test.dart`'s *a closing sheet takes no second
tap* fails.
**See:** ADR-0198, `shell/grow.dart` (`_close`).

### A hand-off opens the next sheet from the window when the row is gone
**Looks like:** `Grown.handOff` falls back to `ShellScope.window` - the
whole window - when the row that opened the sheet is no longer mounted,
so the next sheet rises instead of growing out of anything.
**Actually:** two panes wide that is the usual case. To do is the pane, a
task replaces it (ADR-0101: the pane never navigates), and the task's row
goes with To do. *Open the note* checked `from.mounted`, found nothing,
and did nothing at all - a dead tap on every tablet and open fold. The
window is a context under `ShellScope` that outlives every sheet; a sheet
opened from it is page-sized, so it rises (and two panes wide it fades
into the pane, where the origin does not matter).
**If you change it:** `grow_test.dart`'s *two panes wide, a hand-off opens
the next sheet* fails.
**See:** ADR-0198, `shell/grow.dart` (`handOff`), `shell/shell.dart`
(`ShellScope.window`).

### A grown sheet's paper is a clip, and the clip is not laid out with the panel
**Looks like:** the grown sheet's panel grows or shrinks with its content, so
its paper does too.
**Actually:** the paper is drawn under a `ClipPath` that fills the window and
is shaped to the panel, and a clip that fills the window is never laid out
again when only the panel inside it changes. Until M6 a panel that grew -
the concept trail standing to its full height at its first step, a list that
gained a row - was cut off at its old edge, and a tap on what grew fell
through to the scrim and **closed the sheet**; one that shrank left paper
standing where nothing was. The panel now sits in a `SizeChangedLayoutNotifier`
and every change of its height reclips (`_resized` in `shell/grow.dart`).
**If you change it:** `grow_test.dart`'s "the paper follows a panel that
grows" fails; it was checked failing with the reclip turned off.
**See:** `app/lib/shell/grow.dart` (`_GrowClip`, `_resized`).

### A grown sheet two panes wide has no grip and does not grow
**Looks like:** the grown sheet's growing, its grip and its drag-to-close
are missing on a tablet.
**Actually:** two panes wide it is the pane (ADR-0101, I-76): drawn beside
the list with no scrim, fading in rather than growing out of the row, and
closed by its *Close* - a drag across a pane beside a list is a scroll, not
a dismissal. `_asPane` in `shell/grow.dart` copied the old sheet's pane
(`shell/sheet.dart`, deleted in M6), including claiming the region so a
second row replaces the first.
**If you change it:** `panes_test.dart`'s grown-sheet tests fail.
**See:** ADR-0198 §3, ADR-0101.

### A row goes out the moment the finger moves, before anything scrolls
**Looks like:** `PaperPress` drops its tint too early - the finger is still
down and the row is not lit.
**Actually:** a finger that moves past the touch slop is a scroll, so the
press lets go at once, with no fade, as the old kit's `Pressable` did. Before
7 Dec the Paper press waited for the gesture arena to cancel the tap and then
faded over `pressOut`, so a row stayed lit while the list slid under it and
seemed about to open. A real lift still fades.
**If you change it:** `paper_kit_test.dart`'s *a row lights on touch-down and
goes out when a scroll takes it* fails on the fade's length.
**See:** ADR-0198, `design/paper/kit.dart` (`PaperPress._move`).

### A form builds the whole page under the title, not a body
**Looks like:** a form opens with `showGrown(page:)` rather than `body:` and
`foot:`, and `FormSheet` lays out its own scroll (`SheetScroll`) and foot
(`SheetFoot`) - where a body and a foot builder would read more simply.
**Actually:** *Save* is in the foot, outside the scroll, and has to read
what was typed in the fields. With two builders they are two subtrees, so
the typed words would have to live above both - in a holder outside the
form, as step 2 of M3 first built it (`around` and a `ChangeNotifier`).
That broke every form's own test, which mounts the form on its own. As one
widget building both, the form's own `State` holds the words, `setState`
redraws both, and the state goes when the sheet does. `SheetScroll` and
`SheetFoot` read the grown sheet's margins and physics from an inherited
widget; standing alone - a test, the camera - they are only their child
and a gap, so the same form draws in a plain scroll view.
**If you change it:** `FormSheet` is a page, never a body: inside `body:`
its `SheetScroll` would be a `Flexible` inside a scroll view, and throw.
`paper_kit_test.dart`'s form test checks the foot hears the fields, stays
above the keyboard, and the state is disposed on close.
**See:** ADR-0198 §1, `design/paper/sheets.dart`, `shell/grow.dart`.

### A choice's `label` is drawn; `heard` is not
**Looks like:** `PaperChoice` takes both `label` and `heard`, two names
for the same group.
**Actually:** `label` is drawn above the pills (`FieldLabel`) and is also
what a screen reader says. `heard` is said and never drawn - for a choice
that already sits under a heading of its own (Edit Today's *Setups* under
the sheet's title). Until 7 Dec 2026 `label` was only heard, so every
form's choice - *Counted by*, *Kind*, *Days a week* - showed pills with no name.
**If you change it:** pass `label` when nothing above names the choice,
`heard` when something does; never both, or it is said twice.
`paper_kit_test.dart` checks the name is drawn above the first pill.
**See:** `design/paper/kit.dart` (`PaperChoice`, `FieldLabel`).

### A grown sheet handed a whole page rises instead of growing
**Looks like:** `showGrown(origin)` ignores its origin and rises from the
window's foot, though nobody passed `rise: true`.
**Actually:** an origin taller than 40% of the window was not the thing
tapped. The screens still in the old look (You, the desk, Settings, a
concept) hand their whole page as the origin, because an old `AppRow`'s
tap gives no context of its own; growing out of the page read as the
page shrinking into a sheet. So `_origin()` in `grow.dart` treats a
page-sized origin as nothing tapped. A converted list passes the row
(`PaperRow.onTap` hands over the row's own context), and grows from it.
**If you change it:** keep it until every caller passes a row; then it
can go. `grow_test.dart` checks a page-sized origin rises.
**See:** ADR-0198 §4, `shell/grow.dart` (`_origin`).

### A list that opens another sheet either hands off or stacks - pick on purpose
**Looks like:** Capture closes before *Say it* opens, but the kept page
stays under *Remind me later*; the same "row opens a sheet" done two ways.
**Actually:** ADR-0198 §2. A menu that only leads somewhere (Capture's
ways in, a task's *Open the note*) **hands off** with `Grown.handOff`: it
goes home, then the next sheet opens from what was tapped to open it - its
own context is gone by then - so one *Close* lands where the reader
started. A list the reader comes back to (the kept page, money, To do and
its tasks) **stacks**: the next sheet grows out of the row, and the list
is there, unchanged, when it closes. `GrownScope.origin` is what
`handOff` opens from.
**If you change it:** never call `ShellScope.dismissTop()` and then open
from the closing sheet's context: that context is unmounted by the time
the next sheet measures it. `lists_test.dart` drives both.
**See:** ADR-0198 §2, `shell/grow.dart` (`Grown.handOff`).

### The screen's answers are not current the moment `act` returns
**Looks like:** a test writes with `host.act(...)` and reads `host.view`
straight after, and the write is there - so code does the same.
**Actually:** only under `flutter test`. On a phone the refresh after a
write is read on the core's own isolate (ADR-0199) and arrives a refresh
later - about 35 ms on the build machine for a year of ops. A screen that
writes and then reads `view` in the same handler sees the answers from
before the write. Read what you need **before** writing (as `look_back.dart`
and `_heard` do), or let the rebuild that follows the refresh draw it. A
screen that builds a write from what it shows - a whole setting, the
opposite of a switch - keeps what it last wrote until the next view arrives
(`ward.dart`'s `_written`, Today's `_ticking`): the host never shows a read
older than the last write, so the next view always has it. A write on
something the first tap already took (a second tap on *Go now*) throws
`BrainError`; `goAhead` answers null for it.
**If you change it:** do not make the refresh synchronous again to fix one
screen; draw that screen's pending state instead. `worker_test.dart`
drives the real isolate; widget tests never will.
**See:** ADR-0199, `core/view.dart` (`_reread`, `_rereadAway`).

### A handle is freed through `_retire`, never `close()`
**Looks like:** `_reopen` and `dispose` hand the old handle to `_retire`
instead of closing it, and sometimes it outlives the host.
**Actually:** a refresh read on the core's isolate is fifty-odd calls. The
library's gate keeps out one call at a time, not a whole refresh, so a
handle freed between two of them would be read after it was gone. For the
same reason a reply is only checked against the live log
(`brain.opCount == reading.opsAfter`) once it is known to be for the
current handle: `_retired()` may just have freed the old one. `_retire`
frees it at once when no read is in flight, else when the read comes back
(`_retired`). The same goes for ending the isolate.
**If you change it:** never call `brain.close()` on the host's handle
directly. A new FFI entry point that takes a handle must enter the gate
(`crates/ffi/tests/gate.rs` fails otherwise).
**See:** ADR-0199 §6, I-91.

### A refit holds the gate for the whole replay
**Looks like:** a tap that writes, made just as the app goes to the
background, can wait a moment before its tick shows.
**Actually:** `_fit` runs `refit()` / `refitAll()` on the core's isolate,
and each is one call into the library: one turn of the gate, held for a
replay of the whole log (twice for the weights). The screen keeps drawing
meanwhile, which it did not when the fit ran on it; a write waits its turn,
as it always waited for the fit to end. Fits run when the app leaves the
front, so this is rare by design.
**If you change it:** do not split a fit into many calls to share the gate
- a write landing between two halves of a fit would be fitted against half
a log. Do not move fits back onto the UI isolate either.
**See:** ADR-0199, `core/view.dart` (`_fit`), `core/worker.dart` (`fit`).

### `cargo test --workspace` fills a cloud session's disk
**Looks like:** the suite fails to link with *No space left on device*, or
`could not compile` for a test nobody touched.
**Actually:** a cloud session's disk is a fixed allowance, and the debug
test binaries carry full debug info: `target/debug` reached 9.6 GB on
8 Dec 2026, on top of the Android and WASM builds. Build the tests without
it - `CARGO_INCREMENTAL=0 CARGO_PROFILE_DEV_DEBUG=0 cargo test --workspace`
came to 1.1 GB and ran all 1,591 tests. `target/debug`, `app/build` and the
per-target Android directories are all rebuildable; the `.so` files that
matter are the copies in `jniLibs/`.
**If you change it:** nothing in the repo depends on debug info in the test
binaries; a backtrace still names the test.
**See:** the `ship-check` skill.

### `sense()` asks everything; coming back does not
**Looks like:** after a resume a fresh step count or screen time did not
reach the plan, though `sense()` reads them every time.
**Actually:** coming back calls `_senseAgain`, which asks the calendar every
time but Usage access and Health Connect only after five minutes, a grant
change, or a short answer (ADR-0200). `sense()` - what a screen calls after
the reader changed a grant or a permission - still asks everything, and a
pass running when it is called is followed by one fresh pass. Every pass is
shared (`OnePass`), so two callers never read the phone twice.
**If you change it:** call `sense()` from a screen that just changed what
may be read, never `_senseAgain`; and do not add a second pass beside the
shared one, which is the waste this removed.
**See:** ADR-0200, `core/sensing.dart`, `core/view.dart` (`_sense`).

### A `Timer.periodic` keeps running behind `TickerMode` and in the background
**Looks like:** the shell quiets hidden tabs with `TickerMode(enabled:
false)`, so a hidden screen's timer is quiet too.
**Actually:** `TickerMode` stops `Ticker`s - animations - and never a
`Timer`. Today's minute timer rebuilt it behind the other tabs and with the
phone in a pocket until 8 Dec 2026. Anything that follows the clock on
screen uses a `Beat` (`core/beat.dart`): it fires on the boundary, stops in
the background, and is told `seen` from `TickerMode.valuesOf(context)` in
`didChangeDependencies`. `seen` never beats - it is set mid-build, and a
setState there would throw.
**If you change it:** dispose a `Beat` inside a widget test's body, not in
`addTearDown`: the binding checks for pending timers first.
**See:** ADR-0200, `screens/your_day.dart` (`_minute`).

### A class nudge with no course is not a broken class nudge
**Looks like:** `plan.nudges` holds a `NudgeKind::Class` nudge whose `course`
is `None`, ten minutes before a class, so the course lookup failed and the
*Attended* / *Missed* buttons went missing.
**Actually:** it is the line before a class (ADR-0210). It reuses the kind
so the schema did not move, and its missing course is what keeps Android
from showing the buttons (`Nudges.kt`: `kind == "class" &&
!course.isNullOrEmpty()`): there is nothing to mark before a class. It is
set only when `life::before_class` has something to say, so most classes
have no such nudge. A test looking for *the* class nudge should pick it by
`course` or by time, not take the first `Class` it finds.
**If you change it:** give it a course and it grows two buttons that mark
attendance for a class that has not happened.
**See:** ADR-0210, `session.rs` (`life_nudges`), `crates/core/tests/week.rs`.

### A card due while its recall is still above 90%
**Looks like:** `Knowledge::due` returns a card whose recall is 0.92, or
leaves out one at 0.88, so the queue and the map (`Temperature::Cooling`)
disagree and the 0.9 check looks broken.
**Actually:** easy days (ADR-0214). A review is spread a day either way
(two for a long interval, 5% past a month) by the card's own id and last
review, and one that would fall on a day off is asked from the start of
the day before. FSRS is untouched; it scores the review with the days that
really passed. An interval under two days is never moved, so a card still
being learned is due exactly when its recall falls.
**If you change it:** "fix" it back to `recall < target` and reviews pile
onto one day again and land on the reader's holidays; make the spread
weigh other cards' days and a card in today's queue can vanish when another
is answered.
**See:** ADR-0214, `crates/core/src/easy.rs`, `crates/core/tests/easy_days.rs`.
