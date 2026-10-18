# ADR-0112: Keep the screen from a Quick Settings tile

- **Status:** Accepted - 18 Oct 2026
- **Date:** 2026-10-18
- **Deciders:** the owner (*"let it have Google notes and oneplus plus mind app
  features too"*, 17 Oct 2026; part 3 of the three they chose, in order, and
  **a Quick Settings tile** as the gesture), with Claude
- **Builds on:** [ADR-0076](0076-capture-from-outside-the-app.md) (the capture
  tile, and why a tile never starts the microphone),
  [ADR-0080](0080-catching-what-is-made-elsewhere-on-the-phone.md) §1 and
  [ADR-0083](0083-a-screenshot-arrives-by-share-like-a-message.md) (what may be
  read before *Keep*, and the one pipeline a screenshot takes),
  [ADR-0111](0111-dates-found-in-what-you-keep-offered-to-your-calendar.md)
  (what a kept screen then offers)

## Context

OnePlus's Plus Mind keeps what is on screen in one gesture. Here, on 18 Oct
2026, the same thing took five: the phone's own screenshot, its share button,
*Keep in Nogging*, the review, *Keep*. ADR-0083 took the screenshot watcher out
on 23 Sep - a screenshot reaches the app only because the reader shared it -
and that stands: nothing here watches anything.

The owner chose a **Quick Settings tile**: one swipe from anywhere, over any
app. A tile cannot simply open Nogging, because then the screen it keeps is
Nogging's. It has to capture *what is behind it*.

Two rules decide how:

- **Rule 4**: nothing is recorded without an explicit action. ADR-0080 §1 says
  a *caught* thing - noticed, not asked for - is not read before *Keep*.
- **A screenshot takes one pipeline** (ADR-0083): read on the phone, the core
  says what it is, the reader keeps it or does not. A second pipeline would be
  a second set of rules about the same image.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **MediaProjection, from the tile** | Android's own prompt on every capture (from Android 14 a projection is single-use and always asked); no standing permission; works over any app | Two taps (the tile, then *Start*); a status-bar chip while it runs; Android's prompt cannot be reworded |
| An accessibility service (`takeScreenshot`, API 30) | One tap, no prompt | A standing power that can read every screen - ADR-0109's `ScreenAllowed`, not built - granted for a one-tap convenience; Play restricts it to accessibility tools |
| The phone's screenshot, then share (ADR-0083) | Built | Five steps, which is what the owner asked to be rid of |
| Being the phone's assistant (`VoiceInteractionService`) | Long-press home keeps the screen | Replaces the reader's assistant to save a tap |

## Decision

1. **A second tile, *Keep the screen*** (`Keeping.kt`), beside ADR-0076's
   *Capture*. A reader adds either, both or neither; the app offers it once,
   through Android's own *add tile* dialog, as it offers *Capture*.
2. **A tap starts nothing but Android's prompt.** The tile opens a
   transparent activity that asks for a projection of the whole display
   (`MediaProjectionConfig.createConfigForDefaultDisplay` from Android 14,
   whose prompt otherwise offers a single app; Android 13's prompt is the whole
   display already). A refusal, or the back key, is the end: nothing was
   captured.
3. **One frame, and the projection stops.** On *Start*, a foreground service
   of type `mediaProjection` takes a single frame once the prompt has gone,
   writes it to the app's own cache, stops the projection and stops itself.
   The notification it must show says what it is doing for the half second it
   does it. The transparent activity stays on top, drawing nothing, until the
   frame is saved, and then opens Nogging: Android lets a visible activity
   start another, and refuses a service in the background.
4. **The frame takes the screenshot's own pipeline** (ADR-0083): Nogging opens
   on it as if it had been shared. It is read on the phone (ML Kit, then
   `brain_read_shot`), the review sheet shows what was read, and **nothing is
   written until *Keep*** - which writes the note, which opens on its dates
   (ADR-0111).
5. **Read before *Keep*, and why rule 4 holds.** ADR-0080 §1 forbids reading a
   *caught* thing before *Keep*, because the reader did not ask for it. This
   is asked for twice - the tile, and Android's *Start* - exactly as a share is
   asked for, so it is read to show the review, as a share is. Rule 4 says
   *recorded*: an ignored review leaves no op.
6. **The image is not kept.** The cache file is deleted the moment it has been
   read, and any left by a process that died is deleted on the next capture.
   Only the words the reader keeps become a note.
7. **No op, no schema change.** There is no standing consent to record:
   Android asks every time, and a capture is an act, like a share - not a
   signal, like screen time (`WatchingAllowed`).
8. **Android only.** iOS lets an app capture only its own screen, or a
   broadcast extension the reader starts from Control Centre; that is its own
   decision, not taken here.

## Consequences

- **Easy:** a poster, a timetable, a page in another app is two taps from
  being a note with its dates offered.
- **Every phone this app runs on** (minSdk 33). From Android 14 the prompt is
  asked for the whole display; on 13 it is the whole display anyway.
- **What is on screen is what is kept**: a notification, an OTP, a chat. The
  review shows it all before anything is written, and Android 15's sensitive
  content protection blanks what it recognises during a projection.
- **A frame can catch the prompt fading.** The service waits for it to go;
  the core already recognises the status bar and navigation as furniture.
- **Forecloses:** a capture with no prompt. That is an accessibility service
  and ADR-0109's `ScreenAllowed`, behind its own yes.
- **Untested on a device** when written: no emulator in the session that
  built it. `docs/runbooks/run-on-android.md` is the next step.

## Revisit when

- Android lets a tile capture without a projection prompt.
- Readers add the tile and never use it: then it comes out.
- iOS is built.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
