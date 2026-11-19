# ADR-0172: Practice placed in the day

- **Status:** Accepted - 12 Nov 2026. Built the same day; tested in the
  core, at the wire and in the app's reading of the day. **Not yet on a
  device.**
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. Practice phase 2 was the owner's
  (`feat-practice-tracking`, 5 Nov 2026: Goated's features done Saekhi's
  way), listed in ADR-0153 as *sessions placed in the day like exercise*.
  Built at *"Continue and make other features work and update core
  accordingly to the fullest"*.
- **Builds on:** ADR-0153 (practice: `SkillSet` with sessions a week and
  minutes a session), ADR-0145 (exercise placed by a weekly target),
  ADR-0157 (the Coach's offer of practice).
- **No schema change:** sessions a week and minutes were already in
  `SkillSet`; the day reads them.

## Context

A skill could carry *3 sessions a week, 30 minutes each*, but the day never
held one. The only way practice reached Today was the Coach's go-ahead
offer, and only once the week could no longer be caught without today -
a rescue, not a plan. Exercise has been placed by its weekly target since
ADR-0145.

Close choices:

1. **Fixed or flowing.** Exercise is fixed: the reader gave a window and it
   is placed in it. A skill has no window. **Flowing**, like study: after
   the study and the list, at the time the reader usually practises - read
   from the middle of their own session starts once there are three - when
   that is still ahead, and never past bed.
2. **Which days.** Exercise spreads sessions with a day between hard ones.
   For a skill: **due when not practised today, the week still wants
   sessions, and either the days left are only just enough or as many days
   have passed since the last as the week spreads them** (seven over the
   sessions a week). Never a make-up pile; at most two skills a day.
3. **Capacity.** The day's size (ADR-0145) is study sized to the record.
   Practice is the reader's own time, as the gym is; it is **not counted
   against that size**, and quiet hours still cut it.
4. **The Coach.** Its offer and a placed block for the same skill would say
   the same thing twice. The offer now **steps aside when the plan placed
   the session**, and still speaks when the plan could not (no room before
   bed).

## Decision

- `practice::due_today(life, now, offset) -> Vec<Due { skill, name,
  minutes, why, usual }>`, with reasons *"2 of 3 this week, from your plan
  for it"* and *"2 of 3 this week, and the week has just enough days
  left"*. A skill with no sessions planned is never placed.
- `Known::practice`, and `BlockKind::Practice` placed after study and
  tasks. A block carries `skill: Option<SkillId>`; its source is *"Your
  practice plan"*.
- The wire's day has `kind: "practice"` and `skill`.
- **Today**: a practice block on now offers **Start**, which starts the
  skill's own clock (ADR-0153's, the one Path starts); tapping it in the
  timeline opens the skill. The morning brief says *"Practise Guitar"*;
  the home-screen calendar widget shows it as practice.

## Not done, said plainly

- **Not on a device.**
- No notification for the block, and no live notification for the running
  clock (both phase 2, both still to come).
- The journal with photos and video, a Reel shared into a skill, screen
  time beside practice and skills on the Atlas remain phase 2's.

## Revisit when

- Testers find practice landing at a bad time: let a skill carry a window,
  as the exercise plan does - a field on `SkillSet`, which needs its own
  ADR.
