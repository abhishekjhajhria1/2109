# ADR-0099: Noticing a drift, only on the places the reader names

- **Status:** Accepted — built 29 Sep 2026: `DriftingAllowed` (schema 12 → 13,
  a widening), `Shape::may_notice_drift`, the notice composed by the core in
  the reader's tone, and the browser's sitting clock with its own harness.
  Browser only
- **Date:** 2026-09-29
- **Deciders:** the owner (asked 15 Sep 2026 for *"a notice when you are
  doom-surfing"*; *"complete all the tasks"*, 29 Sep), with Claude
- **Builds on:** [ADR-0015](0015-the-companion.md) (the companion),
  [ADR-0057](0057-observing-behind-a-first-start-ask.md) (a grant never widens
  under somebody who is not looking),
  [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md) (a signal can
  be an argument without ever being an op), AGENTS.md rule 4

## Context

The owner asked for a notice when they are doom-surfing. The extension could
always see which tab is in front - it holds `<all_urls>` for the page button -
and has never looked, because rule 4 says a permission is what the API *can*
do and only an op is what the reader *agreed* it should.

The nearest existing grant is `WatchingAllowed`, and it cannot be reused. The
popup asks for it in these words: *"Idle to active, nothing else."* Anybody who
said yes to that said yes to exactly that. Letting the same op now mean "and
which sites you are on" is the widening ADR-0057 forbids by name.

Three product rules shape the rest. **No streaks, no totals, no scores**: a
number of hours wasted this week is a score, and a score of failure is still a
score. **Lead with what is about to be lost** (the anti-addiction rule): the
honest reason to close a feed is a concept slipping, not a timer. And
**nothing about the reader's day leaves the device or enters the log that does
not have to**.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Reuse `WatchingAllowed` | No schema change | Widens a grant that was described as "idle to active, nothing else" - ADR-0057 |
| A built-in list of "distracting" sites | Works on day one | The app deciding what counts as wasting time is a judgement about the person; a researcher's YouTube is their library |
| Record time on sites as ops, so the core can see patterns | The core could learn drifting hours | A permanent, exported, synced record of somebody's browsing. No |
| **A new consent carrying the reader's own places and their own threshold; time kept only for the sitting, in the browser; the core composes what is said** (chosen) | Nothing is looked at that the reader did not name; nothing about the sitting is kept; the words are the core's | One more op kind; the browser only |

## Decision

1. **`DriftingAllowed { granted, places, minutes }`**, a new op kind, schema
   12 → 13, a widening. The whole setting in one op, superseding the last, as
   `RoutineSet` is. `places` are hosts the reader wrote (`youtube.com`),
   normalised by the core (lowercase, no scheme, no path, no `www.`), at most
   twelve; `minutes` is when a notice may come, 10 to 120. Absence is off, as
   with every consent in this log.
2. **Only the active tab's host, only against that list.** `m.youtube.com`
   matches `youtube.com`; nothing else about a page is read. A host not on the
   list is never timed, never kept, never compared again.
3. **The sitting lives in the browser and nowhere else.** Continuous time on
   any of the places while the browser is in front and the machine is active;
   it ends after three minutes away from all of them, on idle or on lock. It is
   held in the extension's own storage for the sitting only - never an op,
   never synced, never exported, and never totalled across sittings.
4. **The core decides and composes** (`drift_notice`): nothing before the
   reader's threshold, and then one sentence that leads with the concept
   slipping fastest and the cards that would hold it; failing that, the cards
   due; failing that, the plain time and nothing else. In the reader's tone.
5. **Once a sitting, at most three a day**, as a quiet notification; a click
   opens what is fading. Not shared with the companion's one unprompted word a
   day: that is the app deciding to speak, and this is the reader having asked
   to be told.
6. **Refused, on record:** blocking a site, a count of days without drifting,
   a weekly total, a comparison with anybody. The notice says what is at stake
   and stops.

## Consequences

**Easy:** a reader who asked to be caught drifting is caught, in their own
words' tone, with the one thing worth closing the tab for. Withdrawing is one
op and the browser stops looking at the next tab switch.

**Hard:**

- **The phone has no equivalent.** Android's usage access is a special
  permission Play restricts and iOS gives nothing comparable (DECISIONS,
  *Free-time reminders*). The op syncs to the phone and changes nothing there.
- It leans on the `<all_urls>` host permission that DECISIONS already lists as
  the hardest part of a store review. If that permission is narrowed to
  `activeTab`, this needs the `tabs` permission instead, which reads every
  tab's URL - a disclosure the listing will have to name.
- The places are in the log, so they are in the export and on the reader's
  other devices. That is intended: "which sites could 11x see in March" must be
  answerable a year later, and the list is the reader's own sentence.

**Forecloses:** drifting as data the core learns from; any site list the app
chooses on the reader's behalf.

## Revisit when

- A phone platform offers a per-app time signal behind an ordinary permission.
- Readers set a threshold and then turn it off within a week - then the
  notice is nagging, and the default or the wording is wrong.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
