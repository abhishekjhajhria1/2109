# ADR-0114: Nogging as the phone's assistant

- **Status:** Accepted - 18 Oct 2026
- **Date:** 2026-10-18
- **Deciders:** the owner (18 Oct 2026: the powers Play would refuse, done
  *"like it happens in a OnePlus Plus Mind ... we are building an assistant, a
  second brain, a butler"*), with Claude
- **Builds on:** [ADR-0109](0109-the-refused-powers-are-built-each-behind-its-own-yes.md)
  (the accessibility screen reader, which this replaces for Play),
  [ADR-0112](0112-keep-the-screen-from-a-quick-settings-tile.md) (the tile, and
  why a capture asked for may be read before *Keep*),
  [ADR-0083](0083-a-screenshot-arrives-by-share-like-a-message.md) (the one
  pipeline a screen takes)

## Context

ADR-0109 accepted an accessibility service that would read other apps' screens
so the second brain could offer what the reader was looking at. Play's
Accessibility API policy keeps that API for assistive tools, and its January
2026 update prohibits using it to let an app initiate, plan and execute actions
on its own. Built as ADR-0109 describes, it does not reach Play.

OnePlus's Plus Mind, Gemini, and the third-party assistants on Play reach the
screen another way. **Android gives the screen to the phone's default
assistant**, when the reader long-presses the power button or swipes from a
corner, and only then: a `VoiceInteractionSession` receives the current
screen's view structure (`AssistStructure`: its text, where each line sits) and
a screenshot, each gated by the reader's own *Assist* settings.

Two constraints came with it:

- **The assistant role is the reader's to give**, in Android's Settings
  (*Default apps → Digital assistant app*). Apps can ask to hold the role but
  cannot take it, and whatever answered the press before - usually Gemini -
  stops answering it.
- **An assistant must name a speech recognizer** (`recognitionService`), and
  when it becomes the assistant Android may make that the phone's default
  recognizer. A stub that refuses would break voice input in other apps.

## Options considered

| Option | Pro | Con |
|---|---|---|
| ADR-0109's accessibility service | Sees every screen, no gesture | Play's Accessibility policy; a standing power over every app |
| **The default-assistant role** | Play's own route; the screen's real text (no OCR, so exact words and positions); asked for by a press, every time | The reader gives up Gemini on that press; Android's own UI for choosing it |
| Only the tile (ADR-0112) | Built | Two taps and Android's prompt every time, and OCR of pixels |

## Decision

1. **Nogging can be the phone's assistant**: `Assisting` (a
   `VoiceInteractionService`), `AssistingSessions`, and the session `Assist`.
   The tile stays, for a reader who keeps Gemini.
2. **A press reads the screen the reader is on, once.** `Assist` turns the
   `AssistStructure` into lines with their positions - the same shape OCR
   produces - and hands them to the screenshot's own pipeline (ADR-0083): the
   core reads them (`brain_read_shot`), the review sheet shows them, and
   **nothing is written until *Keep***. A screen whose app gives no structure
   (a secure window, or *Use text from screen* turned off) falls back to the
   screenshot, read by OCR as a kept screen is (ADR-0112). Neither is kept.
3. **Read before *Keep*, for ADR-0112's reason.** The press is the reader
   asking, as the tile is; it is not a caught thing (ADR-0080 §1). Rule 4 says
   *recorded*: an ignored review leaves nothing.
4. **The lines never travel in an intent.** The session runs in the app's own
   process and leaves them in memory for the activity it opens; an intent from
   another app naming the same action finds nothing to open.
5. **The recognizer passes through.** `Hearing`, the `recognitionService`,
   forwards every request to another recognizer on the phone - the first that
   is not Nogging's - so voice typing elsewhere keeps working if Android makes
   it the default. With none to forward to it says so (`ERROR_CLIENT`), and
   never pretends to listen.
6. **Offered once, from You**, with what it replaces said plainly: *Hold the
   power button anywhere and Nogging reads what's on screen - instead of
   Gemini.* The row opens Android's own setting; once Nogging holds the role,
   the row says so and how to change it back.
7. **No op.** As the tile: no standing consent is recorded, because nothing is
   read without the press, and Android's role is the reader's yes.

## Consequences

- **Plus Mind's gesture, on Play**: a long press anywhere, the exact words on
  screen, the dates in them (ADR-0111) one tap later.
- **Better than OCR** where an app gives its structure: no misread characters,
  links and long pages included. Where it does not, OCR as before.
- **The reader loses Gemini on that press** while Nogging holds the role. You
  says so before they choose, and after.
- **Untested on a device** when written - no emulator in the session that
  built it. The recognizer pass-through and the session's timing are the two
  things a first run must check (`docs/runbooks/run-on-android.md`).
- **Forecloses:** reading a screen without a press. That remains ADR-0109's
  accessibility service, which Play does not accept.

## Revisit when

- Android offers the screen to an app that is not the assistant.
- Readers hold the role and never press: then it comes out of You.
- iOS is built (it has no equivalent role).

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
