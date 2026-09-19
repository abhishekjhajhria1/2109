# ADR-0072: The recogniser is replaceable, and the syllabus biases it

- **Status:** Accepted — the bias is built; Whisper is specified here and not
  yet built
- **Date:** 2026-09-18
- **Deciders:** the user, asking for far better speech-to-text and for automatic
  notes, and accepting a large app if that is what it costs — *"even instagram
  occupies 1 gb"*
- **Builds on:** [ADR-0027](0027-perception-at-the-edge-meaning-in-the-core.md)
  (perception at the edge, meaning in the core),
  [ADR-0051](0051-speech-is-the-platforms-and-everything-after-the-words-is-ours.md)
  (speech is the platform's, and everything after the words is ours)

## Context

ADR-0051 put the platform recogniser behind a hundred lines of Kotlin and kept
everything after the words in Rust. The half that has aged badly is the
recogniser itself: a small on-device model has never heard of *Thevenin* or
*conditional probability*, and a reader studying in Indian English, or switching
into Hindi mid-sentence, gets a transcript that needs more repair than typing
would have.

Two things changed underneath that.

- **Android 13 takes a list of words to expect.** `EXTRA_BIASING_STRINGS` costs
  nothing, downloads nothing, and we have the perfect list: the reader's own
  syllabus.
- **iOS 26 replaced its recogniser.** `SpeechAnalyzer` and `SpeechTranscriber`
  are on-device, long-form, and **the model is downloaded and managed by the
  system**, so on iOS a good transcriber costs us no app size and no licence.

And Whisper became genuinely shippable on a phone: MIT code, MIT weights, and
quantized files small enough to download on demand.

## Decision

### 1. The engine sits behind one contract, and is not the feature

`Dictation` in `app/lib/core/speech.dart` is the whole surface: start, stop, a
partial transcript, a final one. **Every engine below it is an implementation
detail** — the platform recogniser today, Whisper tomorrow, Apple's transcriber
on iOS — and nothing above it changes when one is swapped.

Everything after the words stays in Rust and is untouched by any of this:
`Utterance::hear` lights concepts on a partial, `polish` cleans a transcript,
`note_save_ops` writes it. **That is why the engine is replaceable at all.**

### 2. The syllabus biases the recogniser (built)

Up to **one hundred** concept titles travel with `start`. A hundred because a
bias list is a hint and a long one dilutes itself; the first hundred the core
lists, because that is stable across launches and choosing the *right* hundred
would need a signal for what somebody is about to say, which does not exist.
Below Android 13 the extra is ignored and nothing depends on it.

### 3. Whisper is the next engine, and never ships in the APK

| Model | Full | Quantized q5_1 | For |
|---|---|---|---|
| `tiny.en` | 75 MB | **31 MB** | a cheap phone, English only |
| `base.en` | 142 MB | **57 MB** | the default |
| `small` | 466 MB | **182 MB** | multilingual, including Hinglish |

Rules that go with it:

- **Downloaded on first use, as data, verified against a pinned SHA-256.** Never
  bundled, and never executable — downloading code is what gets an app pulled;
  downloading a model file is not.
- **There is no per-language Whisper.** One multilingual file covers every
  language and the `.en` variants are the same size, so the size lever is
  quantization, not locale. The language is *forced* at runtime from the
  reader's locale, which is faster and more accurate than detection.
- **A second engine stays possible.** Vosk ships genuinely per-language models
  at about 50 MB, including Indian English, and if a 57 MB download turns out to
  be a real barrier it goes behind the same contract. It is not first, because
  it is weaker at punctuation and at code-switching, which is the case that
  matters most here.

### 4. iOS takes the platform's transcriber, not a model of ours

`SpeechAnalyzer` costs no app size, no licence and no download of ours.

### 5. What we will not build

**Call recording.** Google Play closed the accessibility route in 2022 and only
dialer apps may record; iOS exposes no call audio at all. An app that did it
would be sideloaded or removed. Recording *a room* — a lecture, a meeting, a
conversation — is allowed and is most of the value, and it is the thing to
build.

## Consequences

- **Licensing is settled and cheap:** whisper.cpp is MIT and the Whisper weights
  are MIT, so commercial use is fine. The obligation is to carry the notices,
  which means an "Open source notices" screen before any of it ships.
- Recording a room needs `RECORD_AUDIO`, a microphone foreground service with a
  visible notification, and an accurate data-safety answer — audio processed on
  device, not collected. All of that is true of this design, so the form is easy
  to fill in honestly.
- **Consent is not ours to give.** The app says once that telling the people in
  the room is the reader's job, and it never starts recording by itself.
- A bias list is a hint, not a vocabulary: a word not on it is still
  recognisable, and a word on it is not guaranteed. Nothing may depend on it.

## Revisit when

- Android ships an on-device transcriber of Whisper's quality, the way iOS 26
  did. Then the model download is dead weight and this becomes a platform call
  on both sides.
- A 57 MB download measurably stops people — then Vosk's 50 MB per-language
  models go behind the same contract as a second option.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
