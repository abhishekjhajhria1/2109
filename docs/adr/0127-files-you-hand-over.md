# ADR-0127: Files you hand over - PDFs, and the bookmark exports students arrive with

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words, 25 Oct 2026:
  *"Complete the pending half baked and planned but priorities features
  first"*, then *"Do whatever is and will be good"*. Pocket, Raindrop and
  Instapaper import was approved earlier (`DECISIONS.md`).
- **Plan step:** M23 (`docs/plans/2026-10-19-the-plan.md`).

## Context

Coaching notes, official guides and past papers arrive as PDFs, and a PDF
had no way in. Readers leaving Pocket (shut in 2026), Raindrop or Instapaper
arrive with an export file of hundreds of links and nowhere to put it.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A PDF's words kept as a note; an export's links kept as bookmarks** (chosen) | No schema change; existing paths; nothing fetched in bulk | A PDF's words live in a note, not beside the file |
| A PDF as a capture holding its words (`CaptureRead`) | Beside the reader's saved pages | A file has no address; a `CaptureSaved` would need an invented URL |
| A PDF library (PDFium, pdf.js) | Text from every PDF on every Android | A large native dependency; `architecture.md` asks for a reason first |
| Fetch every imported page at once | Words searchable at once | Hundreds of requests at once from a phone, and pages nobody opens |

## Decision

1. **PDFs, by share and by choice.** `SEND application/pdf`, and *A PDF* on
   the capture sheet (Android's file picker). The phone takes the words out
   - **Android 15's own PDF text** where it exists; before 15, and for a
   scanned PDF with no text, **each page drawn and read by the same on-phone
   recogniser a screenshot uses, at most 20 pages**. No new library.
2. **The core makes paragraphs** (`page::document`): lines joined at blank
   lines, a hyphen-broken word mended, a page break ending a paragraph, and
   **cut at a page's 60,000 characters** on a paragraph (ADR-0115), the cut
   said. The review shows the file's name, its pages and about how many
   words, how it begins, and says when the words came from pictures or were
   cut. **Nothing is written until *Keep***, which makes a note titled with
   the file's name, the paragraphs quoted. The file is not kept.
3. **Bookmark exports** (`bookmarks::read`, pure): Pocket, Raindrop and
   Instapaper CSV (told apart by their columns) and any Netscape bookmarks
   HTML. Each `http`/`https` link once, in file order, at most 5,000 an
   import with the rest said; a row that is not a link is counted, never
   guessed at. Settings > Your data, *Bring in your bookmarks*: every link
   not kept before becomes a bookmark in *To read* (`CaptureSaved`), and
   **nothing is fetched** - each page's words are read when it is opened.
   Importing the same file again adds nothing.

## Consequences

- No schema change.
- `brain_document_note` and `brain_bookmark_import` cross both boundaries,
  in the byte-parity test.
- **Not built**: a PDF link shared as an address, downloaded once on tap.
  The privacy policy will say so when it is.
- **It forecloses** fetching an import's pages in bulk, and keeping a PDF
  file itself.

## Revisit when

- Scanned PDFs longer than 20 pages are common: read the rest on request.
- Readers want a PDF's pages beside the note: that is a file store, and a
  new ADR.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
