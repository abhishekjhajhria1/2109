# ADR-0109: The refused powers are built, each behind its own yes

- **Status:** Accepted — 5 Oct 2026. Supersedes the *Refused* rows of
  [ADR-0108](0108-the-second-brain-may-act-on-the-phone-each-power-asked-for.md);
  everything else in ADR-0108 stands
- **Date:** 2026-10-05
- **Deciders:** the owner (*"for things that you think we shouldnt do we will
  do as everything stays on users device and its upto useer to give
  permission t our app if he wants it or not so build everything"*, 5 Oct
  2026), with Claude
- **Builds on:** [ADR-0015](0015-the-companion.md) (consent is an op),
  [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md) (a signal is
  an argument), [ADR-0080](0080-catching-what-is-made-elsewhere-on-the-phone.md)
  (noticed is not kept), [ADR-0083](0083-a-screenshot-arrives-by-share-like-a-message.md)

## Context

ADR-0108 refused six powers: an accessibility service, reading other apps'
notifications, location, contacts, the microphone in the background, and
the photo library. Its reasons were two kinds, and the owner answered one of
them:

- **Product reasons** (*Nogging never asks where anyone is*). The owner's
  answer: the data stays on the device, and whether to grant a power is the
  reader's decision, not the product's. That is the owner's call to make.
- **Store reasons** (Play restricts accessibility services, broad photo
  access and background location). These change how a power is *delivered*,
  not whether it exists - the rule recorded on 23 Sep 2026 (*keep services,
  change delivery*). The sideloaded build carries every power; a store build
  strips what its store refuses, by build flag, and says so on You.

What does not change is AGENTS.md rule 4: **consent is an op, off by
default, withdrawable, auditable** - and ADR-0080's line that **a thing
noticed is not a thing kept**.

## Decision

Each power gets its own consent op (a `Change::Widens` step, per the
`new-op` skill), is asked for at the moment it is first worth it, and is
read only when the core's `may_*` answer is yes. For each, the narrowest
delivery that gives the reader the whole feature:

| Power | What it is for | How it is delivered | What is ever written |
|---|---|---|---|
| **Accessibility service** (`ScreenAllowed`) | Notice what the reader is reading in other apps, so the second brain can say *"you've been reading about Bayes' theorem - open it?"* | The service reads the visible text of the foreground window only while the reader has it switched on in Android's settings; Kotlin hands the text to the core as an argument, the core matches it against the lexicon, and only concept ids come back | Nothing, until the reader taps the offer: then the ordinary `ConceptTouched` |
| **Other apps' notifications** (`NotificationsAllowed`) | Count interruptions as a focus signal for `suggest`; offer a task when a message looks like a deadline | A notification listener; text is an argument, matched and dropped | Nothing until a tap: then `TaskAdded` |
| **Location** (`PlacesAllowed`) | *"At the library: a 25-minute block fits"* | While-in-use location when the app opens, compared on the device with places the reader named; no background location | The place's *name* only; coordinates stay in device storage outside the log, which may sync |
| **Contacts** | Invite a study partner | Android's contact picker, which needs **no permission** and returns only the one contact chosen - the same feature with less power, so no op is needed | The invite, as today |
| **Microphone in the background** | Keep listening for the reader's words when they leave the app | The existing listening feature continues in a foreground service with its notification; it is only ever *started* by the reader (Android forbids starting it from the background) | As the listening feature already writes |
| **Photo library** (`PhotosAllowed`) | Offer a new screenshot or photo of notes to Keep | A media observer that sees *that* a new image exists, never its pixels, until the reader taps Keep - ADR-0080's design, restored | Nothing until Keep |

## Consequences

- **Rule 4 survives because it says *recorded*.** Several of these read
  other apps' content as an argument; none writes it down without a tap.
  Anything that would write what the reader does elsewhere without a tap
  needs its own ADR saying so out loud.
- **The store build and the sideloaded build differ.** You says which powers
  this build has. A Play listing will need declarations for the accessibility
  service and possibly the photo permission, or the store build leaves them
  out.
- **More to explain.** Every power has one sentence on You: what is read,
  when, and what is kept - for most of them, nothing.
- **This is the widest the product has ever reached.** If any power turns
  out to be used to surprise a reader rather than serve them, it comes out.

## Revisit when

- A store build is prepared.
- A reader is surprised by what one of these noticed.
- Android changes what a foreground service or an accessibility service may
  do.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
