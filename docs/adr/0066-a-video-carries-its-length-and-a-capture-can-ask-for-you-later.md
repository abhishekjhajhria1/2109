# ADR-0066: A video carries its own length, and a capture can ask for you later

- **Status:** Accepted
- **Date:** 2026-09-15
- **Deciders:** the user, asking for watch-later video and reminders from a web
  page to reach the second brain
- **Builds on:** [ADR-0001](0001-append-only-op-log.md) (the op log),
  [ADR-0006](0006-capture-carries-its-length.md) (a capture carries its length),
  [ADR-0014](0014-widening-the-schema.md) (widening),
  [ADR-0035](0035-the-promise-and-the-refusal-of-the-streak.md) (what pressure
  is allowed to be)

## Context

Two asks arrived together and only one of them turned out to be missing.

**Watch-later video was already built.** `CaptureKind::Video` has been in the
schema since the companion landed, and `extract.js` has detected YouTube,
youtu.be, Vimeo and any page carrying a `<video>` with little text since it was
written. Saving a lecture with Alt+S has always produced a video capture.

What is broken is what the library then says about it. ADR-0006 settled that a
capture carries its length and that reading time is *derived* rather than
stored, so the words-per-minute constant stays tunable:

```rust
(self.words > 0).then(|| self.words.div_ceil(WORDS_PER_MINUTE).max(1))
```

For an article that is right. For a video it is a number about the wrong thing.
`words` on a YouTube page is the description, the channel name and whatever
chrome the extractor caught - so a forty-five minute lecture is filed as a six
minute read, and the inbox's "4h 20m waiting", which exists precisely because a
count of unread items tells nobody anything actionable, is quietly wrong by
hours. Every number this product shows has to survive being checked, and this
one cannot.

`Screenshot` already faces the same question and answers it honestly: it has no
word count, `minutes()` returns `None`, and a companion says "a couple of
minutes" from the kind rather than inventing a figure. Video is the case where
the true length exists, is on the page, and simply was never carried.

**Reminders are genuinely new.** Nothing in the log says "bring this back to me
on Thursday". The companion speaks on a routine the reader set, and the
`library` projection knows what is waiting, but a reader who wants one
particular thing at one particular time has nowhere to put that.

## Options considered

### Carrying a video's length

| Option | Pro | Con |
|---|---|---|
| Put the duration in `words` | No schema change at all | `words` means words. Two units in one field is the kind of thing that is discovered years later by somebody debugging a reading-time constant, and ADR-0006 derives from this field precisely so it stays one thing |
| A new `VideoSaved` op kind | Unambiguous | A video is a capture. Every projection folding `CaptureSaved` would need a second arm forever, and `CaptureKind` already exists to answer exactly this question |
| **An optional `seconds` on `CaptureSaved`** | Old ops are byte-identical; the field is absent for everything that is not a video; `minutes()` prefers it when present and falls back otherwise | One more optional field on the op that already has the most of them |
| Report `None` for video, as `Screenshot` does | Honest, and needs nothing | Throws away a number the page is holding. "We do not know" is the right answer only when it is true |

### Reminders

| Option | Pro | Con |
|---|---|---|
| **One per capture, re-settable** | Two variants, no new id type, and "move it to Friday" is just setting it again | A reader cannot hold two reminders on one thing. Nobody has asked to |
| Reminders with their own ids | Several per capture, each cancellable | A `ReminderId`, a projection reconciling them, and a screen that has to explain which is which - for a need that has not appeared |
| Remind me about a bare url | No need to save first | It puts a url and a title into the log outside the capture flow, which is a second door for page text to enter. One door is the design |
| Log the firing as an op | A complete record | Delivery is not learning. `background.js` already keeps "we already pinged today" in storage rather than the log, on the stated grounds that scheduling exhaust makes a log stop being worth reading |

## Decision

### 1. `CaptureSaved` gains an optional `seconds`

```rust
/// How long the thing actually runs, in seconds.
///
/// Present for a video and absent for everything else.
#[serde(default, skip_serializing_if = "Option::is_none")]
seconds: Option<u32>,
```

Absent rather than `null`, so an op written before this field existed is
byte-identical to one written after it by a reader who saved an article - the
same shape ADR-0057 used for `revealed_ms` and `via`.

`Item::minutes` prefers it when it is there:

- `seconds` present → the real running time, rounded up to the minute.
- otherwise `words` → reading time, exactly as ADR-0006 says.
- neither → `None`, exactly as `Screenshot` already gets.

**The unit stays seconds in the log and minutes at the surface.** A ninety
second video is a real thing and rounding it to "1 minute" at the point of
capture would throw away a fact to save four bits.

### 2. `ReminderSet` and `ReminderCleared`

```rust
ReminderSet { capture: CaptureId, at: Timestamp },
ReminderCleared { capture: CaptureId },
```

One reminder per capture. Setting again moves it, because the log is ordered and
the last one wins - there is no state to reconcile and no id to invent.
Cancelling is a later fact rather than an erasure, which is what the log has
always required.

**A reminder names a capture, never a bare url.** Reminding somebody about a
page they did not save would mean putting that page's address and title into the
log through a second door, and the capture flow is deliberately the only one.
Ask for a reminder on a page and the page is saved first; that is not a
workaround, it is what wanting to come back to something means.

**Firing is not an op.** A reminder that has come due is delivery, and delivery
lives in `chrome.storage` beside the "we already pinged today" flag that
`background.js` has kept there since the companion was built, for the reason
written next to it: an append-only log that fills with scheduling exhaust stops
being a log anybody wants to read. What *is* in the log is the intent, which is
a fact about the reader, and what they did afterwards, which they were going to
record anyway by opening the thing.

### 3. Schema 8 → 9, one bump, `Change::Widens`

Both changes ride one version. Two bumps would mean two migration steps and two
rounds of every surface learning the same news, for changes that land together.

`apply` is `nothing`: no stored op changes shape, a v8 log is a valid v9 log, and
a v8 build refuses a v9 log at the sync guard rather than dropping what it
cannot read.

### 4. The app moves in the same commit

`app/lib/core/brain.dart` holds `expectedSchema` and **refuses a log whose
version does not match**. Bumping the core without it would leave the repository
in a state where the app declines its own core. It goes to 9 here.

## Consequences

**What this makes easy.** The inbox's waiting time becomes true for the first
time on a library with videos in it. Anything that already reads `minutes()` -
the backlog figure, the companion's sense of what fits in twenty-five minutes -
gets the correction for free, because the rule lives in the projection rather
than in a surface.

**What it costs.** The extension has to find a duration on the page, and pages
lie or change. When it cannot find one the field is simply absent and the
behaviour is exactly today's, so a failure here is a non-event rather than a
wrong number.

**What it forecloses.** Two reminders on one capture, without another ADR. And
reminding somebody about something they have not saved - which is deliberate,
and is the boundary that keeps one door into the log.

**What it does not do.** It does not make the app show any of this. The app
guards the schema and is updated to accept it; surfacing a reminder there is a
later change.

## Revisit when

- Somebody wants two reminders on one capture, or a recurring one. §2 is why
  there is one, and the answer may well be yes by then.
- A capture kind other than video turns out to have a real duration - an audio
  clip, a saved lecture recording. `seconds` is already general enough; the
  question would only be which kinds may set it.
- The reader wants a reminder without a save. That is a product decision about
  the second door, not a technical one.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
