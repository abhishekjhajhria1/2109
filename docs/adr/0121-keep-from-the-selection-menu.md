# ADR-0121: Keep from the selection menu of any app

- **Status:** Accepted - 25 Oct 2026 (part of plan step M17)
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude (the label *Keep in Nogging*, the
  plan's recommendation).

## Context

Getting words in from another app took a share, which many apps bury, or a
copy and a return to the app. Android's `ACTION_PROCESS_TEXT` (API 23, no
permission) puts an entry in every app's text-selection menu: the reader
selects and taps, which is exactly the explicit action rule 4 asks for.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **An alias of the main screen for `PROCESS_TEXT`, into the text review** (chosen) | No new screen, no permission; the same review a shared text gets | The app opens over the one the reader was in |
| A floating bubble that reads selections | Fewer taps | Reads before a tap; refused (ADR-0083) |
| Hook Circle to Search or Lens | Popular | No public API; any hook is undocumented and refused |

## Decision

`KeepSelection`, an `activity-alias` of `MainActivity` labelled *Keep in
Nogging*, takes `PROCESS_TEXT` for `text/plain`. `textFrom` routes
`EXTRA_PROCESS_TEXT` into the ADR-0102 text path - the same review, the same
*Keep*. **Nothing is returned**: no `setResult` with text, so the other app's
selection is never replaced, read-only or not. Circle to Search and Lens are
reached only by the reader's own Share or Copy.

## Consequences

- Settings > Ways in says where it is; the privacy-policy draft names it.
- **Not built in this step** (the rest of M17): several images in one share
  (`SEND_MULTIPLE`) and Direct Share ranking on every share.
- **It forecloses** editing another app's text from here.

## Revisit when

- Readers keep long selections they meant as a link: the review should offer
  the page instead.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
