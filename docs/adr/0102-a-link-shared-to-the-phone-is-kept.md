# ADR-0102: A link or words shared to the phone are kept

- **Status:** Accepted — **built 29 Sep 2026**: `inbound::read` in the core,
  `brain_wire::keep_shared` on both boundaries, the `text/plain` share filter
  and share target on Android, the receipt sheet, and the words path through
  the note offer. Not yet shared to on a device
- **Date:** 2026-09-29
- **Deciders:** the owner (*"lets capture more and more things"*, 29 Sep
  2026), with Claude
- **Builds on:** [ADR-0083](0083-a-screenshot-arrives-by-share-like-a-message.md)
  (a screenshot arrives by share), [ADR-0090](0090-what-the-reader-adds-can-be-studied.md)
  (a save is filed against the concepts it names), ADR-0061 (a duplicate is
  refused before it is written)

## Context

On the phone, the one thing that could be shared to 11x was an image. A link
from a browser, a lecture from a video app, a paragraph from a chat - the
commonest things a student meets and wants to keep - could not reach the app
at all: the share sheet did not list it. The phone also wrote no `CaptureSaved`
anywhere, so `fileCapture` had no caller on this surface and nothing the
reader met on the phone ever lit a concept.

`shortcuts.xml` had named the gap: *"Text and links from a browser would be a
widening with its own question about what a shared link becomes."* This ADR is
the answer to that question.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Fetch the shared page and keep it as an article with its text | Word count, full-text filing | A network fetch on every share, pages behind logins fail, and a phone reading a page the reader did not open is more than the share asked for |
| Ask "keep this?" in a sheet before writing anything | Mirrors the clipboard offer | The share already *was* the choice; ADR-0083 took four such taps out of the screenshot path |
| **Keep the link on the share as a bookmark or a video, file it by its words, show a receipt; words with no link go to the note offer** (chosen) | One tap from any app; nothing fetched; filed like a browser save | A link has no word count, so no reading-time estimate |

## Decision

1. **The core reads a share** (`crates/core/src/inbound.rs`): the first
   `http(s)` address in the text, the title from the subject (a browser sends
   the page title), else the words around the link, else the host. YouTube,
   youtu.be and Vimeo links are `video`; every other link is a `bookmark` - a
   link kept without its body. Words with no link are text; whitespace is
   nothing.
2. **`keep_shared`** answers `link` with a `CaptureSaved` op for the surface to
   append (the content hash is the SHA-256 of the address, as the extension
   hashes a bookmark), `duplicate` when a capture at that exact address exists
   (nothing is written), `text`, or `nothing`. It appends nothing itself.
3. **The phone keeps a link on the share**, files it against the concepts its
   title and words name (`fileCapture`, ADR-0090), and shows a receipt:
   *Kept to read, and filed under 2 concepts it names*, with *Remind me later*
   (ADR-0066) and *Done*. Words go to the note offer the clipboard uses,
   headed *Keep what you shared?*.
4. **Android lists 11x for `text/plain`** in the share sheet and in the
   *Keep in 11x* direct-share target.

## Consequences

**Easy:** anything a student meets on the phone - a page, a lecture, a
message - is one share away from the library, and lands on the concepts it is
about.

**Hard:**

- A shared link has no word count, so the queue cannot say how long it takes.
  Opening it in the reader's browser is still the reader's act.
- Duplicates are caught by exact address; the same page with a tracking
  parameter is two captures. Normalising addresses is a judgement about what
  two URLs mean, and it is left for when it is proven to matter.
- iOS: the share extension (`Keep`) still takes images only. Its text half is
  the same core call and is not written.

## Revisit when

- Readers keep links and never open them - then the receipt should offer the
  reader-mode fetch with an explicit tap.
- A tracking-parameter duplicate is reported.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
