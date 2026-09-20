# ADR-0081: Today, composed by the reader

- **Status:** Accepted
- **Date:** 2026-09-20
- **Deciders:** the owner — *"all the features that user would like and we have
  on our app and ecosystem, let user decide if he wants them on his Today
  section"*
- **Builds on:** ADR-0028 (nothing drawn locked — the file is gone; the rule
  survives in `WHAT-WE-ARE-BUILDING.md` and in `readiness::LADDER`),
  [ADR-0056](0056-the-plan-adapts-and-the-switch-that-stops-it.md)
  (`AdaptingAllowed`: a preference in the log rather than on one phone)

## Context

Today is the screen this product is judged on. It currently draws, in order: a
sky and a census, one display sentence, what the core noticed, the foundations
under a diagnosis, what is fading, what is waiting on the reader, the inbox,
what is next, and a way into the curious half — plus a foot holding the review
capsule and the capture key.

Every one of those bands earned its place by argument, and the order is
deliberate. But the arguments were about **a reader**, and readers differ: one
is six weeks from a GMAT and wants the queue and nothing else; another has
stopped preparing and comes back for the map and the curious half.

The ladder (`readiness::LADDER`) decides what has *arrived*. Nothing decides
what a reader **wants**, and the only switch that exists is
`enableEverything` — all or the ladder's pace, with nothing in between.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A device setting | Trivial | Two phones and the browser disagree about one reader's Today. Same argument ADR-0056 already had, same answer |
| One op per band, toggled | Small ops | Reading "what is on Today" means folding an on/off history *and* an order. Ordering across two devices becomes a merge problem with no answer |
| **One op carrying the whole composition** | A layout is one decision. Later op supersedes, as `RoutineSet` does | A band added by a later build is not in an older op. Handled below, and it is the only real cost |
| Let the reader reorder freely | Maximum control | The lead is the one display voice on the screen; letting it be moved below the inbox produces a screen with two headlines and no spine. Refused — see 2 |

## Decision

### 1. `TodayComposed { bands: Vec<Band> }`

The whole wanted list, in draw order, in one op. A later one supersedes
entirely — the same shape as `RoutineSet`, and for the same reason: it is one
decision about one thing, not a pile of independent flags.

Absence of the op is **the default composition**, which is exactly what Today
draws today. A reader who never opens this screen sees no change ever.

### 2. The spine is not composable, and that is not a compromise

Three things are never in the list and can never be turned off:

- **The hero** — the sky, the day, the census. It is the screen's ground.
- **The lead** — the one display sentence. This product exists to say it.
- **The foot** — the capture key, and the review capsule when something is due.
  A reader cannot be allowed to hide the way in, and a reader who hid the
  review capsule would have an app that never mentions the thing it is for.

Everything else is the reader's: `Noticed`, `Missing`, `Fading`, `Asked`,
`Waiting`, `Next`, `Curiosity`.

The chooser says this in one line rather than drawing three rows that cannot be
switched off, because a disabled switch is a worse answer than no switch.

### 3. A band whose feature has not arrived is not in the list

`Readiness` already decides what has arrived, and ADR-0028 says a feature that
has not arrived is not in the widget tree at all — **there is no list of what
you cannot have.** So `Composition::offerable` intersects the reader's wanted
list with what has arrived, and the chooser draws only the intersection.

This is what stops the chooser becoming the tutorial the ladder exists to
avoid. It also means a band the reader turned on stays on and simply reappears
when its feature arrives; turning something off is not the same as never having
had it, and the log keeps both.

### 4. The core answers the order; the surface draws it

`Composition::bands()` returns the ordered list. Today iterates it. **No `if`
in Dart decides whether a band appears** — the same rule as every other screen
(AGENTS.md rule 3), and the reason the browser can grow the same feature later
without re-deriving the policy.

### 5. A band this build does not know is skipped, not dropped

An op written by a newer build may name a band this one has never heard of.
`Band` is `#[serde(other)]`-tolerant at the wire and the unknown value is
ignored when drawing — **but the op is not rewritten**, so downgrading and
upgrading again restores it. An older build silently deleting a reader's layout
would be the worst possible failure here, because they would not notice until
they went looking for something.

## Consequences

**Easy:** a reader who wants a queue and nothing else can have one, without the
app deciding they are a lesser user. The party, the guardian and anything else
still to come get a place to appear without another argument about Today's
order.

**Hard:**

- **The camera now has a combinatorial problem.** It shoots Today; there are
  now 2⁷ compositions. It shoots the default and two named ones (`everything`,
  `queue only`) and no more — a golden per combination is a test suite that
  fails for reasons nobody reads.
- **`_Lead` picks its sentence partly from what else is on screen.** With
  `Fading` off, the fade line may now be the only place something slipping
  would have been said. The core's `headline_kind` already decides this and is
  given the composition, so the logic stayed in one place — but it is one more
  input to the most delicate function on the screen.

**What it forecloses:** Today as a screen whose argument can be read in one
place. It is now a screen with a default argument, and the default is what the
design book describes.

## Revisit when

- Somebody wants to reorder rather than choose. The op already carries order,
  so the core is ready; it is the spine rule in 2 that would need reopening.
- The browser grows a Today worth composing. The op is not phone-shaped and
  should serve both, but nothing has tested that claim.
