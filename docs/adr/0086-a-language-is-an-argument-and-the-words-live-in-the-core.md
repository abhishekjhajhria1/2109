# ADR-0086: A language is an argument, the words live in one catalogue in the core, and each script brings its own type

- **Status:** Proposed — the architecture is for approval now; translating the
  syllabus is deferred by the owner (*"we will do syllabus later"*)
- **Date:** 2026-09-23
- **Deciders:** the owner, with Claude
- **Builds on:** [ADR-0026](0026-names-and-matching-live-in-the-core.md) (names
  and matching live in the core),
  [ADR-0034](0034-prose-in-the-content-bundle.md) (prose is a field on the
  concept), [ADR-0072](0072-the-recogniser-is-replaceable-and-the-syllabus-biases-it.md)
  (fetched models, hash-checked), [ADR-0082](0082-the-syllabus-arrives-from-a-page-host.md)
  (the content host)

## Context

Japanese and Korean readers are now a market to design for (23 Sep 2026). The
app is English-only, and **the reason is structural, not a missing file of
strings.**

- **The core writes the sentences.** *"Integers next: 38 concepts stand on
  it."* is a `format!` in `Session::lead` (`session.rs`). The companion's
  notices, the waiting list (`todo.rs`) and the diagnosis are built the same way.
  `crates/core` and `crates/wire` hold well over a hundred `format!` calls, and
  the sentences a reader sees are among them. This is on purpose: *no screen
  computes anything* (Part 10), and I-9 says every surface gives the same answer.
  So translation cannot be a surface feature. A Flutter string file would
  translate the buttons and leave every finding in English.
- **The tone is already a second axis.** I-22: every notice has copy in every
  tone. A language multiplies that, it does not sit beside it.
- **The type has no Japanese or Korean in it.** Fraunces and the IBM Plex
  faces the app ships carry no kana, kanji or Hangul. Every CJK string falls
  back to a system sans. The one-display-voice rule (ADR-0053) collapses, and the
  headline stops being a headline. Worse, **without a locale on the text,
  Android can draw kanji with Chinese glyph shapes** (Han unification: one code
  point, different regional forms). Japanese readers notice at once.
- **Line breaking is different.** Japanese has no spaces, so a headline breaks
  mid-word (ベイズの定 / 理). Korean has spaces, and its readers expect a line to
  break only at them. `word-break: keep-all` is standard on Korean sites, and
  Flutter has no such switch as far as we know.
- **Matching does not work** (commit `026d73a`, three tests in `lexicon.rs`).
  The tokenizer breaks on non-alphanumerics, so a Japanese sentence is one
  token, and a Korean word carries its particle (정리를 never equals 정리).
- **Reading a screenshot does not work.** Android uses
  `com.google.mlkit:text-recognition`, the Latin-script model. A Japanese or
  Korean question bank reads as nothing. iOS Vision handles both already
  (`Shot.swift`).
- **Typing can corrupt the log.** Japanese and Korean keyboards hold a word as
  *composing* before it is committed. The note editor saves on a five-second
  pause (ADR-0050). A save mid-composition writes half a Hangul syllable into a
  log that can never be edited.

What was considered and did not matter: right-to-left layout. No language on
the table needs it, and it is named under *Revisit when*.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Translate on each surface (Flutter's ARB files, the extension's `_locales`) | The usual way | Leaves every sentence the core writes in English, or moves sentence-building into two surfaces and breaks I-9. Two catalogues, and they drift |
| The reader's language as an **op**, like the tone | Follows the reader across devices | A schema change for something both operating systems already store per app (Android 13+ and iOS both have per-app language settings). A phone in Japanese and a laptop in English is legitimate, not a conflict to resolve |
| **The language as an argument, like `Now`** (proposed) | No schema change. The OS setting is the source. The core stays pure: it never reads the OS, it is told | Every query that returns words gains a parameter |
| Fluent (`fluent-rs`) for the catalogue | Every CLDR plural category, a real message format | A dependency in the core and in the WASM bundle, for three languages that need only *one/other* (Japanese and Korean have no grammatical plural at all) |
| **A small in-house catalogue: named placeholders and one/other** (proposed) | No dependency; deterministic; tiny | Must be replaced the day a language needs more plural categories (Russian, Arabic, Polish). That day is named below |
| A morphological dictionary for matching (MeCab/Kuromoji family) | Real segmentation | 20–50 MB per language for a job whose vocabulary is already known: the syllabus's own titles |

## Decision

### 1. The language is an argument

Every core query that returns words takes a `Lang`: a base language tag, `en`,
`ja` or `ko` at first. **The core never reads the OS locale.** Surfaces pass
the per-app language the OS reports. Anything unknown is `en`. It is not an
op, and the schema does not change. I-9 now reads *same log, same `now`, same
language, same answer*.

### 2. One catalogue, in the core, for all three surfaces

- The words live in `crates/core/strings/<lang>` files, compiled in, so the app
  speaks with no network (I-10).
- Each message is a key with **named** placeholders, so a language may reorder
  them (Japanese is verb-final). It has an optional *one/other* pair, and one
  form per tone where it is a notice.
- **The core formats its own sentences from it.** The surfaces fetch *their*
  words, nav labels, buttons and section labels, once at start
  (`brain_strings(lang)`). So *Review* is one word across the phone and the
  browser. After this, a user-visible string hard-coded in Dart or in the
  extension is the same class of bug as a screen computing `words / 200`.
- **Tests:** every key exists in every language; every placeholder a template
  uses is one the call site supplies; and I-22 widens to *every notice has copy
  in every tone in every language*.
- **Written, not translated.** Japanese and Korean leave the second person out:
  *"You keep missing Factors and multiples"* is 「因数と倍数」で何度もつまずいています /
  '약수와 배수'에서 계속 막히고 있어요. A draft may come from a model; **a native
  speaker signs off before a language ships.** Readers spot machine-translated
  text instantly, and it discounts every honest sentence beside it.
- Dates come from the catalogue too: month and weekday names and the pattern
  (*9月10日(木)*, *9월 10일 (목)*). The app ships no date library, and there is
  no other place one locale's worth of prose could come from.

### 3. The syllabus in another language is an overlay, and it waits

When the owner takes up the syllabus, a language arrives as
`content/<lang>/<bundle>.json`. It holds **only strings**, `title`, `aliases`,
`explanation`, `prompt`, `answer`, `blurb`, keyed by the ids that already
exist, and it is served by the content host (ADR-0082) with no app update. A
missing string falls back to English. **One graph, many languages**: ADR-0003's
idea applied to language. The main bundles' `format` does not move, because
nothing in them changes.

### 4. Matching in scripts without spaces

For runs of Han, kana and Hangul, the core scans for the **syllabus's own
vocabulary** (titles and aliases in the reader's languages), longest match first.
So 条件付き確率 beats 確率, and 정리를 contains 정리. Latin text keeps the
tokenizer. There is no dictionary to download. Single-character titles need a
guard against matching inside longer words, and near misses stay suggestions
(I-34). A plain scan first; the `aho-corasick` crate only if a measurement says
the scan is slow. Search over CJK uses character bigrams.

**This lands with the overlays.** Until the syllabus has Japanese titles, there
is nothing Japanese to match against, and `026d73a`'s tests stay as they are.

### 5. Each script brings its own type

| Script | Display (the finding) | Text |
|---|---|---|
| Latin | Fraunces (unchanged) | IBM Plex Sans (unchanged) |
| Japanese | Shippori Mincho, or Noto Serif JP | IBM Plex Sans JP |
| Korean | Gowun Batang, or Noto Serif KR | IBM Plex Sans KR; Pretendard to be compared |

All are OFL-licensed.

- **Fetched per language, never packaged.** Each face is 5–20 MB. They come
  from the content host on first use of the language, refused unless the
  SHA-256 matches, the way Whisper's model is (ADR-0072). Until then the
  system's own CJK face is used.
- **The locale is set on the app and on text**, so Android picks Japanese
  glyph forms, not Chinese.
- The one-display-voice rule holds per script: the finding gets the Mincho or
  Myeongjo, and nothing else on the screen does.
- CJK text runs at about 1.7 line height, not Latin's 1.5. Tracking is removed
  from CJK labels.
- **Proposed, and the most debatable call here:** section labels stay in the
  Latin instrument voice (Plex Mono capitals: TODAY, NEXT) in every language.
  English labels as ornament over Japanese text are ordinary in Japanese and
  Korean design. The labels are drawn and never announced anyway, and
  `Semantics` carries the reader's language.
- **Line breaks.** Japanese uses phrase boundaries from BudouX's model
  (Apache-2.0, tens of kilobytes), inserted as break opportunities before
  layout. Korean gets word joiners between the syllables of each word, which
  gives `keep-all` by hand. Both live in one Dart widget, because a break
  point decides no meaning (rule 3 is about logic, not layout). The extension
  uses CSS: `word-break: auto-phrase` for Japanese, `keep-all` for Korean.

### 6. Reading screenshots in Japanese and Korean

Android adds ML Kit's Japanese and Korean recognisers in their **Play-services
variants**, which Play services downloads once when the language is in use.
The Latin model stays bundled, because a screenshot must read with no network
(DECISIONS: *What ships to a phone*). iOS is unchanged.

### 7. Nothing half-typed reaches the log

The editor does not save, search or match while the input has a composing
region. It saves when composition ends. This is tested with Gboard and Samsung
Keyboard, in both Japanese and Korean. It applies to English too, and costs
nothing there.

### 8. The rest of what a language touches

- Dictation's language follows the locale. The syllabus bias (ADR-0072) uses
  the reader's language once overlays exist.
- Android declares its languages in `locales_config.xml` (`android:localeConfig`),
  which is what makes the per-app language setting list them. iOS declares
  `CFBundleLocalizations`.
- A store listing and a privacy policy in each language.

**Build order:** 1, 2, 5 and 7 make the app speak Japanese. 3, 4, 6 and the
bias arrive with the syllabus.

## Consequences

**Easy:** one place holds every word the product says, so the phone and the
browser cannot disagree, in any language. A language becomes a catalogue file
plus a native reviewer, not a surface change. And the fonts, the line-breaking
and the input guard are the same work for Korean as for Japanese.

**Hard:**

- **Every sentence site in the core changes** from `format!` to a catalogue
  lookup, and every notice gets two more tones' worth of copy per language.
  This is a large, mechanical change, and the completeness tests are what keep
  it honest.
- Translation is an **operation, not a feature**: a native reviewer per
  language, and every new sentence written in every language before it ships.
- The catalogue adds to the WASM bundle, tens of kilobytes per language.
- A reader on day one in Japanese sees the system face until the display face
  arrives. That is the right trade against a 20 MB APK.

**What it forecloses:** translation on the surfaces, and any sentence composed
outside the core.

## Revisit when

- A language needs more plural categories than *one/other*. Then adopt Fluent
  rather than extend the in-house format.
- Readers want the app in a language other than their phone's (e.g. studying
  Korean with the app in Japanese). Then an in-app override is needed, and
  whether it syncs, which would make it an op, is a new decision.
- A right-to-left language (Arabic, Urdu) or Devanagari display type is taken
  on. Neither is designed for here.
- The Latin section labels read as foreign to Japanese or Korean readers in
  testing.
