# ADR-0051: Speech is the platform's, and everything after the words is ours

- **Status:** Accepted — Android built, iOS owed
- **Date:** 2026-09-06
- **Builds on:** [ADR-0027](0027-perception-at-the-edge-meaning-in-the-core.md),
  [ADR-0050](0050-a-note-is-stored-as-what-was-typed.md)

## Context

The question was whether voice could be done in Flutter, and if not, in Kotlin.

**It cannot be done in Flutter**, and not for a reason that a better package
would fix. Speech recognition needs a microphone and a recogniser, and both are
the operating system's. Every Dart package that offers it is a `MethodChannel`
onto `SpeechRecognizer` and `SFSpeechRecognizer` with a wrapper round it. There
is no third option.

The second half of the question — *is the core strong enough for voice* — has a
better answer than expected. `crates/core/src/voice.rs` has been finished for
some time and does everything that is not perception:

- `Utterance::hear` matches a **partial** transcript against the lexicon and
  reports which concepts are *newly* named, so a star can light up while
  somebody is still talking.
- `polish` cleans a transcript the way the speaker would have typed it: fillers
  out, an immediately repeated word collapsed, a name's real spelling restored
  **only** where the difference is spelling alone.
- `Recall::about` and `mark` grade a spoken free-recall attempt against the
  concepts the syllabus's own cards name.

`brain_heard` and `brain_polish` were already on the FFI. So the whole of voice
was one platform file away, and had been for months.

## Decision

### 1. A Kotlin file, not a package

`android/…/Speech.kt` is a hundred lines against a dependency whose lifecycle
handling we could not read. The lifecycle is the part that matters: a
`SpeechRecognizer` holds the microphone, and one that outlives the screen that
started it is an app quietly listening — which is the exact thing this product
refuses to do. It is released in `onDestroy` and on every error.

It sits beside the ML Kit screenshot reader on the same boundary and has the
same rule: **it produces words and decides nothing about them.**

### 2. On-device, and the promise is only made where it can be kept

From Android 12, `createOnDeviceSpeechRecognizer` is a guarantee that the audio
never leaves the phone. Below that there is no such call, so the intent asks for
`EXTRA_PREFER_OFFLINE` and the app describes it as a request rather than as a
promise.

**The audio is never kept on any version.** The transcript is the capture, so
there is no recording to leak, to sync, or to have to explain.

### 3. The middle state is not a formality

Hold to talk, release to **read it back**, tap to keep. A recogniser deciding
what you said is not an explicit user action, and rule 4 says nothing is
captured without one — so releasing puts an editable transcript on screen and
the op is written when the reader sends it.

The transcript is editable because a recogniser is wrong often enough that a
product which wrote its guess straight into your notes would be a product you
stopped trusting.

### 4. A spoken thought becomes a **note**

Not a capture. A capture is something you *read* — it carries a url, a title and
a hash of the page, none of which a thought has. Writing is writing, and it
belongs where the rest of the reader's writing is: linked, searchable, and
counted in the same place. This is only possible because ADR-0050 built the
notes half; before that there was nowhere to put it.

### 5. The permission is asked for at the moment it is used

Never at launch. A microphone permission requested by an app you have not yet
asked to listen is one most people refuse, and rightly.

**And a grant does not open the microphone.** This was found on a real device:
the dialog goes up while a finger is on the button and is answered *after* that
finger has lifted, so starting on the grant opened the microphone with nobody
holding anything down and nothing on screen to stop it — the status bar lit up
and the app had no way to say why. The first press asks; the second one talks.

## Consequences

- **The live matching is the feature.** A voice memo app gives you a file. This
  gives you a thought that has already landed somewhere in your own syllabus
  before you finish the sentence. That is `brain_heard` on every partial, with
  the whole transcript sent every time rather than the tail — recognisers
  revise, and a matcher fed only the new words would miss a correction and never
  look again.
- `wire::heard` used to run its own matching loop beside `Utterance`'s. It now
  delegates, because the two disagreed about exactly the case that matters:
  a revision that took a concept's words away would have **un-named** it, and
  un-lighting a star somebody just watched arrive reads as a bug.
- The eleven recogniser errors are worded in `Speech.kt`, each one a state
  somebody can actually be in. The one that matters most — no offline model for
  this language — is fixed in the system settings and nowhere in this app, so it
  says so. On a bare emulator this is exactly what happens, and the app names it
  rather than shrugging.
- `Utterance::resuming` is new: a boundary cannot hold state between two calls,
  so the surface hands back what it has been told and gets the answer a
  long-lived `Utterance` would give.

## What is still owed

- **iOS.** `SFSpeechRecognizer` is the same shape and belongs in a Swift file
  beside `Speech.kt`. Until it exists, `Dictation.available` answers false there
  and the surface draws the absence rather than a button that does nothing.
- **Free recall has a boundary and no screen.** `brain_recall_prompt` and
  `brain_mark_recall` are exported and nothing calls them — say what you know
  about a concept out loud, and be marked on it against the concepts the cards
  themselves name. It is rung fourteen of the ladder and the single most
  valuable thing left unbuilt in the core.
- Nothing lights a concept from speech. The named concepts are *offered* — a row
  that opens the concept — rather than recorded as read. Saying a name is
  arguably at least as much as reading one, but "arguably" is not a reason to
  write an op into somebody's history.
