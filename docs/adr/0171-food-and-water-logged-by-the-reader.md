# ADR-0171: Food and water, logged by the reader

- **Status:** Accepted - 12 Nov 2026. Built the same day, schema 31;
  tested in the core, at the wire and on the sheet, and walked with the
  real core. **Not yet on a device.**
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. The decisions are the owner's,
  28 Oct 2026: `dec-health-four` (*health in a hostel: sleep, food and
  water, movement, stress and mood*) and `dec-habits`. Built at *"Continue
  and make other features work and update core accordingly to the
  fullest"*. Plan step M45.

## Context

Sleep (ADR-0156), movement (steps and the exercise plan, ADR-0141 and
ADR-0146), the phone (ADR-0141, ADR-0157) and mood (ADR-0138) already shape
the day. Food and water did not exist. The plan step asks for food and
water, a habit the reader picks, and what the week shows - each newly
recorded thing behind consent, and *nothing said about a condition*.

Close choices:

1. **Consent.** Rule 4 is about signals read from the phone. Nothing here
   is read: the reader taps or says it, as a spend is logged (ADR-0168).
   **No consent op**, because the tap is the explicit action.
2. **A target.** Apps commonly default to eight glasses. That number is a
   rule of thumb, not something Saekhi can stand behind for every body, and
   telling a reader they fell short of it is saying something about their
   health. **No default**: the reader may set glasses a day, and only then
   does the core say *"3 of 8"*.
3. **Meals.** Calories or food names would be a diet tracker, which is not
   what a hostel student asked for. **Whether each meal was eaten or
   skipped** - breakfast, lunch, dinner - is enough to notice a pattern
   without judging it.
4. **Habits.** A habit the reader picks (*meditate, read before bed*) is
   already a goal of their own, counted each week (ADR-0167). **No second
   way to keep one**; the plan step's habit is met by goals.
5. **Taking a glass back.** The log is append-only; a mistaken tap is
   corrected by a negative count, and a day never goes below zero.

## Decision

Three ops, schema 30 to 31, a widening:

- `WaterLogged { glasses: i8 }` - glasses of about 250 ml; negative takes
  back.
- `MealLogged { meal: Meal, ate: bool }` - breakfast, lunch or dinner,
  eaten or skipped; the latest for a meal on a day stands.
- `WaterGoalSet { glasses: u8 }` - glasses a day the reader means; 0 is
  none.

`crates/core/src/health.rs`:

- `heard(text)` reads *"drank 2 glasses of water"*, *"had water"*,
  *"finished a bottle of water"* (2 glasses), *"a litre of water"* (4),
  *"had lunch"*, *"skipped breakfast"*, *"no dinner today"*; refuses
  questions and *"water the plants"*. Read after money, so *"spent 20 on
  water"* stays a spend.
- `today` - *"3 of 8 glasses of water today. Lunch eaten. Breakfast
  skipped."*
- `week` - *"Water on 4 days, about 6 glasses a day."*, *"Breakfast skipped
  on 3 days."*, *"Every meal you logged was eaten."* Plain facts, no
  advice.

Surfaces: Ask offers the log for one tap (*"Log 2 glasses of water?"*,
*"Log breakfast as skipped today?"*) and answers *"how much water did I
drink today"*, *"did I eat breakfast"*; **Food and water** on You with
*+ A glass*, *Take one back*, Ate / Skipped for each meal, and an optional
goal; the Sunday week and the monthly letter (ADR-0170) carry the week's and
the month's water. `brain_health`, and `brain_life_op` kinds `water`,
`meal`, `water_goal`.

## Not done, said plainly

- **Not on a device.**
- No reminder to drink: a nudge about the body is something the reader
  should ask for, and the nudge limits (ADR-0138) would need a new kind.
- No home-screen tap for a glass; it is one tap inside the app.
- Stress beyond the mood tap is not here.

## Revisit when

- Testers ask for a water reminder: a new nudge kind behind its own
  consent, with an ADR.
