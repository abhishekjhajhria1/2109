# ADR-0115: A kept page keeps its words

- **Status:** Accepted - 18 Oct 2026
- **Date:** 2026-10-18
- **Deciders:** the owner (18 Oct 2026: *"Remember properly"* - a link's words,
  related things, one search - first of the four groups of the butler plan),
  with Claude
- **Builds on:** [ADR-0006](0006-capture-carries-its-length.md) (a capture
  carries its length), [ADR-0102](0102-a-link-shared-to-the-phone-is-kept.md)
  (a link shared to the phone is kept), [ADR-0063](0063-the-tree-was-half-the-replay-and-the-index-is-the-rest.md)
  (search)

## Context

A link shared to the phone is kept as its title and its address (ADR-0102), and
a page saved in the browser as its title, address, word count and a content
hash (ADR-0006). **Its words are kept nowhere**: not in the log, not in the
browser's IndexedDB, not in a store beside the log. So the second brain cannot
see inside anything it was given from the web:

- search finds a saved page only by its title (`Session::dress` says so: "a
  capture's body is never stored");
- a shared link has no length, so the queue cannot say how long it takes
  (ADR-0102's own *Hard* list);
- concept filing reads only the title;
- a date in a page (ADR-0111) is never found.

ADR-0006 weighed computing length from stored content and said *"the core
does not hold content - storage does"*: a blob store was the assumed home for a
body. No such store was ever built on any surface, and a store outside the log
is state the log cannot rebuild (rule 2), that does not travel in the backup
the owner chose (ADR-0113), and that the export would have to learn about.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A blob store beside the log, keyed by `content_hash` | ADR-0006's assumed design; the log stays small | Built nowhere; outside the log, so outside rebuild, sync, backup and export; projections cannot read it without I/O |
| **The readable text in the log, in its own op** | One place for everything kept; search, length, filing and dates follow from a fold; it travels and exports with the rest | The log grows - a page is tens of kilobytes where an op was hundreds of bytes |
| Fetch the page again whenever it is needed | Nothing stored | Needs the network to search; pages change and vanish |

## Decision

1. **`CaptureRead { capture, text }`** - the readable words of a saved page,
   as read on the device that kept it. A widening, schema 16 to 17. The last
   one for a capture is its text.
2. **The core reads the page** (`page.rs`): given the HTML, it takes the
   `<article>`, else the `<main>`, else the body; drops scripts, styles,
   navigation, headers, footers, asides, forms and comments; turns block
   elements into paragraphs and decodes entities. No dependency - a page is
   read the same way on every surface.
3. **At most 60,000 characters**, cut at a paragraph - most articles whole, a
   book chapter not. The cut is said: the text ends where it ends, and the
   word count is of what was kept.
4. **The phone reads a link when it is kept**: the share is the asking
   (ADR-0102), and fetching the page is what the reader's browser did a moment
   before. Not a video page, whose words are not the video. A page that will not
   load stays a bookmark, as before.
5. **What follows from the fold**: search indexes the words (as the capture,
   weighted below its title), a shared link gains a reading time, and the
   excerpt under a search hit is the passage that matched.

## Consequences

- **The second brain sees inside what it was given**: a saved page is found by
  what it says.
- **The log grows** by the page's text: a hundred articles is a few megabytes.
  ADR-0113's 25 MB cloud backup is the first ceiling; the export and, later,
  sync are the way past it.
- **The text is someone else's words, kept for the reader alone** - as a page
  saved for offline reading is. It is never shared: the connector's *Notes*
  grant (ADR-0089) carries notes, not pages.
- **`Session::dress`'s comment is no longer true** and changes with this.
- **Not here, and not refused:** the browser sending `CaptureRead` too (its
  extractor reads a live page, and could), dates found in a page, and pages
  behind a login.

## Revisit when

- A reader's log approaches the backup ceiling because of pages.
- Sync ships: a page's text may then want its own transfer.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
