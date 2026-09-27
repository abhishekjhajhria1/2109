# ADR-0077: What a guardian sees — the payload, and the three answers that settled the rest

- **Status:** Accepted — the payload is built: `core::shared`, the wire, both
  boundaries, 14 tests. **The surface and the transport are
  [ADR-0096](0096-studying-with-someone-codes-sealed-boxes-and-a-free-host.md)**
  (26 Sep 2026): codes and QR, sealed boxes, and a host on Cloudflare
- **Date:** 2026-09-20
- **Deciders:** the user, answering the three questions this had been blocked on
  since 17 Sep — *"nothing beyond QR and codes, group is multiway, people can
  sign in using emails"*
- **Builds on:** [ADR-0069](0069-the-phone-is-the-hub-and-the-browser-calls-it-by-code.md)
  (pairing by six digits). **ADR-0009 and ADR-0033 are referenced throughout
  this codebase and neither file is in `docs/adr/` any more** — both were
  removed on 2 Sep 2026 and are in the zip. Their arguments survive in
  `projection/party.rs`'s header (the party, the anti-comparison rule, and why
  `PartnerSeen` was rejected) and in `WHAT-WE-ARE-BUILDING.md`. Read the
  projection before changing anything here

## Context

The guardian feature was described in earlier sessions as *not built*. **That
was wrong, and worth correcting in writing.** What already existed:

- `PartnerPinned`, `PartnerReleased` and `SharingAllowed` ops, with
  `ShareGrain::{Nothing, Shape, Warmth}` and `Nothing` as `default()`
- `projection::party` — a roster and a grain, ten tests, alphabetical order and
  nothing countable anywhere in it
- `wire::party`, and the three op builders
- Both boundaries, including the C header
- I-39, with two tests naming it

What did **not** exist, and what nobody had noticed was missing: **a function
that produces the thing a guardian actually looks at.** The grain could be
chosen, recorded, drawn and withdrawn, and there was no code anywhere that
turned it into a payload. The feature was a consent mechanism with nothing on
the other side of it.

## Decision

### 1. `core::shared` is the second — and last — door out of the device

`Session::brief` was the first, and its own doc comment argues for there being
exactly one place a reviewer reads to answer *what do we send?*. There are now
two, and they are separate rather than merged because **a brief goes to a model
and this goes to a person the reader knows**, and almost nothing is safe in
both. A brief may carry days-until-exam; a guardian may not, because a date is
a thing to be measured against.

Two doors, each small enough to read in a sitting, is the right number. A third
would not be.

### 2. The payload is concept ids, edges, and — at `Warmth` — five words

And the specification is almost entirely a list of what is absent:

| Not carried | Because |
|---|---|
| Any count or total | A number is a thing to be ahead of |
| Any date or duration | *When* invites *how often*, which is an attendance record about another person |
| Recall figures, percentages, streaks, ranks | Even at `Warmth` what travels is the five words the map draws, never the number underneath |
| Captured content — notes, highlights, titles, urls | None of it is the reader's *shape* |
| Names and identity | Concept **ids** only; the receiver resolves them against the same syllabus they already hold |
| The edge *kind* | Why two things connect is the syllabus's business, and both sides have the syllabus |

Two rules do the rest of the work:

- **An edge travels only when both ends were met.** One end outside the list
  would say *this person is one step from X* about a concept they have never
  touched, which is more than either grain agreed to.
- **`Shape` carries no temperature field at all** — absent from the bytes, not
  present-and-null. A field that exists is a field somebody eventually fills in,
  and a shape that quietly carried warmth would look exactly like a shape on
  every screen that drew it.

### 3. Empty is not the same as absent

A reader who allowed sharing and has met nothing produces an **empty** shape.
One who never allowed it produces `null`. *They said yes and have not started*
and *they have not said yes* are different facts and a surface has to be able
to draw them apart.

### 4. The three answers, and what each settles

- **Nothing beyond QR and codes.** No directory, no search by name, no phone
  number — which was already refused on cost grounds and is now refused on
  design grounds too. ADR-0069's six-digit pairing is the mechanism to extend.
- **A group is multi-way.** Which the existing ops already express: everyone
  pins everyone, and **each person sets their own grain**. There is no group
  grain and there must not be one — a single switch over what several people
  reveal is one person consenting on another's behalf.
- **Sign-in is by email.** This is the consequential one, below.

### 5. What the answers do not settle, and must be decided next

**Codes and QR say how people *meet*. They do not say how the shape *travels*
afterwards.** A guardian is typically not in the room on the days that matter,
so something has to carry the payload between two devices that are not on the
same network.

That means a relay, and — given "sign in with email" — **accounts**. This would
be the first server and the first identity this product has ever had, in an
app whose whole architecture is a local-first op log. It is a real fork and it
gets its own ADR before a line of it is written. The free-stack work
(`docs/runbooks/free-stack.md`) is the obvious substrate: Supabase has email
auth and row-level security on its free tier, and `db/setup.py` already stands
the project up.

Two things are already known about that design and are recorded here so they
are not rediscovered:

- **The op log must not go through it.** Only the payload above. A relay that
  carried ops would be a server that could read everything.
- **Liveness stays off the device.** `projection::party`'s header already
  argues this at length: last-seen is a day-resolution answer the relay can give
  because it observes every push, and it must never become an op.

## Consequences

- The consent mechanism finally has something on the other side of it.
- 14 new tests, 8 of which assert the serialised **bytes** rather than the
  struct — because the struct is not what travels.
- A mutation check caught three of four deliberate leaks. The fourth —
  removing the edge sort — could not be caught, because `ConceptGraph` already
  iterates in order; the test now states the ordering as a contract so the day
  that changes, this fails rather than two devices quietly disagreeing.
- **Nothing can use any of it yet.** No screen on the phone, nothing in the
  extension, and no way for a payload to reach another human being.

## Revisit when

- The relay and identity ADR is written. Until then this is a payload with
  nowhere to go, which is the correct order to build it in: what travels is
  decidable without knowing what carries it, and the reverse is not true.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
