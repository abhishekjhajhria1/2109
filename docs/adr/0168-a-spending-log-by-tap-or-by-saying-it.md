# ADR-0168: A spending log by tap or by saying it

- **Status:** Accepted - 12 Nov 2026. Built the same day, schema 30;
  tested in the core, at the wire, on the sheet, and walked with the real
  core. **Not yet on a device.**
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. The decision is the owner's, 28 Oct
  2026 (`dec-spending-log`): *spending is a quick log by voice or tap only
  - no notification reading, no statements*; college life includes *money
  and budget* (`dec-college-life`). Built at *"Continue with development"*,
  after *"features I wanted to add do them"* (11 Nov 2026). Plan step M42.

## Context

A student's week has money in it - the canteen, autos, prints, a recharge -
and the plan step was small: *"spent 120 on lunch"*, said or tapped, and the
week's total in the Sunday review. Ask already offers a deed for one tap
(ADR-0165), and goals already count Monday-to-Sunday weeks (ADR-0167), so
both shapes existed.

The choices that were close:

1. **What names a spend, so it can be taken back.** A new `SpendId` minted
   at the edge, like every other id (ADR-0005) - or the `Spent` op's own id.
   Ask's offer is built by the core, which mints no ids, and the wire only
   knows the op's id when it encodes the op. **The op's own id** names the
   spend: a spend is one event, never changed, only taken back, so it needs
   no identity beyond the op that recorded it. `SpendDropped { spent }`
   carries that id.
2. **A budget or not.** The plan step says only a log. `dec-college-life`
   says *money and budget*, and a total with nothing to hold it against is a
   number that does not help. **An optional weekly budget**, one op, off
   until set.
3. **Currencies.** Rupees only would be simplest, and wrong for the first
   student abroad. **Every spend carries its three-letter code**; a week is
   counted in one currency (the budget's, else the last one logged), and a
   spend in another stays in the list but out of the total - never added to
   rupees as if it were rupees.
4. **Who reads the kind.** The app could ask the reader to pick food,
   travel and so on every time. **The core reads it from the words**
   (*lunch* is food, *auto* is travel, *xerox* is study) and the form's kind
   chips are optional: one tap fewer for most spends.

## Decision

Three ops, schema 29 to 30, a widening (no stored op changes):

- `Spent { minor, currency, on, kind }` - the amount in the smallest unit
  (paise), the code, the reader's words, and a `SpendKind` (food, travel,
  study, fun, shopping, bills, health, other). Category Activity, fold rank
  0.
- `SpendDropped { spent: OpId }` - taken back. A drop that arrives before
  its spend (another device) still holds.
- `SpendBudgetSet { minor, currency }` - a week's budget; 0 is none.
  Category Intent.

`crates/core/src/money.rs`:

- `heard(text)` reads a spend: it says money went out (*spent, paid,
  bought*) or names a currency (*₹, rs, rupees, $*), holds exactly one
  amount (*120, 45.50, 1,200, 2k*), and is not a question. **A number
  followed by a length of time is not money**: *"spent 45 min on guitar"*
  is practice, and the practice reader now hears *spent* too.
- `read(life, now, offset)` adds up the week: the total, last week, by
  kind, each day, the budget and what is left, and sentences - *"₹250 of
  ₹2,000 this week. ₹1,750 left."*, *"Most on food: ₹200."*, *"About ₹350
  a day keeps you inside it."*, *"₹130 this week, ₹30 over your ₹100."*
- `money(minor, code)` writes an amount: rupees grouped the Indian way
  (*₹1,24,000*), paise only when there are some. The app never formats
  money (I-9).

Surfaces:

- **Ask** offers *"Log ₹120 on lunch?"* with **Log it** (ADR-0165's path:
  read first, written only on the tap), and answers *"how much did I spend
  this week"*, *"what's my budget"* with the week's sentence and a door to
  Money.
- **You** has a *Money this week* row opening the money sheet: the week, a
  bar against the budget, where it went, this week's spends each with
  **Take back**, *Log spending* and *Set a weekly budget*. Ask finds it by
  typing *money*, *spending* or *budget*.
- **The Sunday week** shows *Spent* with the week's sentence when anything
  was logged.
- `brain_spending` (FFI) and `brain_life_op` kinds `spent`,
  `spend_dropped`, `spend_budget`.

**Nothing is read** from notifications, SMS, UPI apps or statements; only
what the reader types or says is recorded (rule 4).

## Not done, said plainly

- **Not on a device.**
- No *"yesterday"*: a spend is logged at the moment it is said.
- No month view, no chart of days (the core answers the days; nothing draws
  them yet), no per-kind budgets, no splitting a bill with friends.
- Spoken spends wait for speech to text (`dec-speech-later`); typed in Ask
  they work today.
- English phrasings only, with the common Indian words for food and travel.

## Revisit when

- Testers log spends in a language or a way `heard` misses: add the words,
  with a test each.
- Anyone asks to read UPI or bank messages for them: that is a new decision
  against `dec-spending-log`, and needs the owner and its own ADR.
