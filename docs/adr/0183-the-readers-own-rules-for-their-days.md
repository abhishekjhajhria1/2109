# ADR-0183: The reader's own rules for their days

- **Status:** Accepted - 15 Nov 2026. Built the same day: the reader, the
  planner's limits and the fold tested in the core; offered, kept, listed,
  searched and taken away through the real compiled core; the whole path -
  said in Ask, kept on the tap, read back and taken away in Settings - in the
  app walk. **Not on a device.**
- **Date:** 2026-11-15
- **Deciders:** the owner, with Claude. Asked 2 Nov 2026 (`q-core-rules`):
  rules, triggers and a watch list the core runs for weeks offline. Answered
  15 Nov 2026: *"Your own rules - 'Never study after 11', 'gym Mon/Wed/Fri at
  7', 'go easy after bad sleep': rules the core follows every day (M54)."*
- **Builds on:** ADR-0103 (tasks and a day the core plans), ADR-0165 (what is
  said to be done is offered, written on the tap), ADR-0030 (a proposal back,
  installed by a tap), ADR-0129 (search of what was kept, with no model).
- **Schema 35**: `RuleSet { rule, said, kind }` and `RuleDropped { rule }`,
  widenings.

## Context

A student says *"never study after 11"* once and means it every night. The
planner (`crates/core/src/day.rs`) placed study wherever the day had room up
to the quiet hours, and the only way to change that was to move each block.
Horizon (M58) will one day draft rules for the reader; the core needs a
place to keep them first, and the reader should be able to write them
without it.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A few rule kinds the core reads from a sentence, offered in Ask and kept on a tap** (chosen) | Said the way a student says it; checked by the core; runs offline for good; Horizon can write the same op later | Only the kinds the core knows - anything else is not a rule yet |
| A rules form in Settings | Exact | A form for a sentence; nobody opens Settings to say how their nights go |
| A general rule language (conditions, actions) | Anything expressible | A language for a student to get wrong; the core cannot say plainly what an arbitrary rule will do |
| Keep rules on the phone, not in the log | No schema change | Lost with the phone; not auditable; derived state that is not rebuilt from ops (rule 2) |

## Decision

1. **Four kinds, in the core** (`crates/core/src/rules.rs`): *no study after*
   a time, *no study before* a time, *a day kept free* of study, and *a watch*
   - words whose matches come to Today. Read from English and Hinglish
   (*"never study after 11"*, *"keep Sundays free"*, *"sunday ko chhutti"*,
   *"raat 11 baje ke baad padhai nahi"*, *"bring anything about the Infosys
   drive to Today"*). A bare hour after *after* is the evening, before
   *before* the morning. A question is never a rule.
2. **Offered, then kept on a tap.** Ask checks for a rule before anything
   else and offers it as a deed is offered: *"Make it a rule? No study after
   11:00 pm."* Only the tap writes `RuleSet`, which keeps the reader's own
   words beside the rule the core read. `RuleDropped` takes it away.
3. **The planner follows them** (`day::Limits`): study (review and learning
   blocks) is placed only between the latest *before* and the earliest
   *after*, and not at all on a day kept free. Two rules of a kind keep the
   stricter. Practice, the gym, meals and tasks are not study and are not
   moved.
4. **A watch rule is a search, not a feed.** Today shows the three best
   matches for each watch rule in what the reader kept and wrote, using the
   same search Ask uses (ADR-0129). Nothing new is read to find them.
5. **Read back where they live.** Settings' *Your rhythm* lists each rule in
   the core's words with the reader's below, a tap from gone. Typing *rules*
   in Ask finds that room.
6. **Cleaned again on the fold**: a time past midnight or words for nothing
   are not kept, whatever wrote the op.

## Consequences

- A rule said once shapes every plan after it, offline, until taken away.
- M58 has its target: Horizon drafts a `RuleSet`, the core checks it, the
  reader taps.
- A study block a rule leaves no room for is not placed; Today does not yet
  say a rule is why.

## Not done, said plainly

- **Triggers are not a new kind.** The one the owner named - *go easy after
  bad sleep* - is already what the core does with the sleep signal (a short
  night lightens the day). Others wait for a reader asking for one.
- **"Gym Mon, Wed, Fri at 7"** is the gym routine that *Classes and gym*
  already keeps; it is not read as a rule here.
- **Not on a device.**
- iOS and the extension: the core keeps the rules for them; neither offers or
  lists them yet.

## Revisit when

- Readers say rules in words the reader misses: add phrasings, with tests.
- Horizon (M58) drafts rules: it writes the same op, still on a tap.
- A rule is asked for that is not about study (a meal time, a screen limit):
  a new kind, a widening.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
