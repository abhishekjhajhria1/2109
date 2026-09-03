# ADR-0027: Perception at the edge, meaning in the core

- **Status:** Accepted
- **Date:** 2026-08-30
- **Deciders:** the user, asking how the voice feature and OCR would work in Rust
- **Builds on:** [ADR-0002](0002-rust-core-three-surfaces.md),
  [ADR-0004](0004-api-inference-not-self-hosted.md),
  [ADR-0026](0026-names-and-matching-live-in-the-core.md)

## Context

Two capture paths were asked for that the browser extension cannot have:

- **Speech.** A thought you have between two places is the highest-value thing a
  second brain could hold and the thing it is worst at holding. The share sheet
  cannot help — there is nothing to share. By the time there is a keyboard the
  thought is gone.
- **A photograph.** A page of a book, a whiteboard, a printed problem set.

Both start with a signal that is not text, and the standing rule is that the
core owns all logic. Taken literally that would put a speech recogniser and an
OCR engine in Rust, which is wrong, and the reason it is wrong is worth writing
down because the rule does not say so on its own.

The relevant fact is that **recognition is not a decision.** Turning a waveform
into words, or pixels into glyphs, has one right answer and no product opinion
in it. It needs a microphone or a camera, it needs models measured in hundreds
of megabytes, and both platforms already ship excellent implementations that run
on-device for free and send nothing anywhere: `SFSpeechRecognizer` and
`VNRecognizeTextRequest` on iOS, `SpeechRecognizer` and ML Kit on Android.

What *is* a decision is everything after the words. Which concepts a sentence
named. What order the lines on a page are meant to be read in. Whether a
transcript should say `Bayes' theorem` where somebody said `bayes theorem`. Get
those wrong in two places and a phone and a browser disagree about the same
text.

## Options considered

| Option | Pro | Con |
|---|---|---|
| An OCR engine in the workspace (`leptess`/Tesseract) | Everything in Rust, one implementation | A C dependency and system libraries in a repo that pins a GNU host precisely so `cargo test` costs nothing. Worse output than either platform's. Enormous, for a result we would then have to fix up anyway |
| Our own speech models | The literal reading of "in house" | A departure from ADR-0004's settled decision that inference is a hosted API, and a different project. Also worse, also on-device-hostile |
| Platform recognition, and everything after it on the surface too | No core change; ships fastest | Two matchers, two reading-order algorithms, two transcript cleaners. The phone and the browser light different stars for the same sentence — I-9 broken where a user can see it |
| **Platform recognition, everything after it in the core** | One matcher, one reading order, one cleaner. The recogniser sits behind a single boundary and can be swapped without touching a screen | The core gains modules that exist to serve inputs it cannot itself obtain, which needs this ADR to not look like drift |

## Decision

**The platform turns signal into text. The core turns text into knowledge.**

```text
  microphone ─> platform recogniser ─┐
  camera ─────> platform OCR ────────┼─> text ─> brain-core ─> ops
  browser ────> page extraction ─────┘          (lexicon, voice,
                                                 ingest, blocks)
```

Three modules implement the core half, and each exists because the alternative
was writing it twice:

- **`lexicon`** — what a concept is called, and which concepts a stretch of text
  names. Shared by all three inputs. See ADR-0026.
- **`voice`** — live matching against a *partial* transcript (the whole partial
  every time, not the delta, because recognisers revise), and `polish`: fillers
  out, a repeated word collapsed, a name respelled **only** where the difference
  is punctuation. Also `Recall`, which marks a spoken free-recall attempt
  against the concepts the target's own cards mention.
- **`ingest`** — OCR lines with boxes to paragraphs in reading order: columns
  found by a gutter sweep, paragraphs split on a vertical gap, hyphens at line
  ends repaired. Pure geometry, and the part most likely to be written
  differently in Swift and Kotlin.

Three rules hold at the boundary:

1. **Release is not commit.** A recogniser deciding what you said is not an
   explicit user action. Stopping shows the transcript; the op is written when
   the person sends it. Rule 4 of `AGENTS.md`, applied to a microphone.
2. **The audio and the image are never kept.** The transcript is the capture.
   There is no recording to leak, to sync, or to have to explain.
3. **None of these functions write an op.** Matching is a question, not an
   event. `crates/wire/tests/prose_in_knowledge_out.rs` asserts it.

## Consequences

Makes easy: a photograph of a textbook lighting the same stars a captured
article would, because after the first step they are the same text. Free recall
on a phone, which was designed and unusable — nobody thumb-types four
paragraphs, and speaking is closer to what an exam tests than writing is.
Swapping the recogniser later without touching a screen.

Makes hard: anything needing acoustic information. Confidence scores, speaker
turns, timing — all discarded at the boundary. If a feature ever needs them,
the boundary is the thing that has to change, and it should be changed
deliberately rather than by widening a DTO.

Forecloses: an in-house recogniser or OCR engine as an incremental step. Both
are now explicitly other projects. It does **not** foreclose an in-house
*product surface* over the platform recogniser — that is what was built.

Also forecloses: reading-order logic on a surface. If a page comes out wrong,
the fix is in `ingest` with a test, not in Swift.

## Revisit when

- A platform recogniser's on-device quality regresses, or a target platform
  ships without one. The boundary is one function wide; a hosted recogniser
  would slot in behind it and would need its own ADR for the privacy change.
- Somebody wants word-level timing — to scrub a transcript against audio that
  was kept, which would mean reversing rule 2.
- The gutter and paragraph thresholds in `ingest` start failing on real pages.
  They are two constants with stated reasoning and asymmetric failure modes;
  fix them with test cases from real photographs, not by guessing.
