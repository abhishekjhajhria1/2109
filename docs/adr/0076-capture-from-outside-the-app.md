# ADR-0076: Capture from outside the app — three shortcuts and a tile

- **Status:** Accepted — built and packaged; **never pressed on a real phone**
- **Date:** 2026-09-19
- **Deciders:** the user, continuing the 2023-devices plan
- **Builds on:** [ADR-0074](0074-capture-has-a-place-and-a-claim.md) (the
  capture key and the three-way sheet),
  [ADR-0075](0075-built-for-phones-launched-from-2023.md) (minSdk 33, which
  makes all of this unconditionally available)

## Context

ADR-0074 gave capture a fixed corner *inside* the app and argued that constant
position is worth more than prominence, because capture is the one thing
somebody does while thinking about something else.

That argument does not stop at the app's edge. The thought arrives while the
phone is locked, or while another app is open — and the fastest capture in the
product still began with finding and opening this app.

## Decision

### 1. Three launcher shortcuts: say it, record the room, write it

The same three the capture sheet offers, **in the same order and the same
words**. A shortcut that said something different would be a second vocabulary
for one feature.

Speaking leads, for the reason it leads everywhere else in this product: it is
fastest, and it is the thing a phone can do that a browser cannot.

### 2. One Quick Settings tile, and it opens the sheet

Quick Settings is one swipe from anywhere, including over the lock screen.

**The tile does not start the microphone.** It lands on the same three-way sheet
the capture key opens. Two reasons, and the second is the one that settles it:

- Same door, same mental model. The tile *is* the capture key, from outside.
- A tile is exactly the sort of thing that gets pressed in a pocket. A control
  that opened the microphone from the lock screen with no chance to see what it
  was about to do is a thing this app should not be capable of.

**The app cannot add the tile**; it asks the system to ask
(`requestAddTileService`, API 33). That is right for something that would
otherwise be an app putting a button on somebody's phone uninvited. Android
offers no way to ask whether the tile is already there, so the row that offers
it stays — the system answers "already added" without troubling anybody.

### 3. Distinct intent actions, never one action and an extra

`…SAY`, `…ROOM`, `…WRITE`, `…CAPTURE`. A static shortcut carries its action
reliably; extras are the part that varies by launcher, and **a capture that
silently became the wrong kind of capture is worse than no shortcut at all.**

### 4. A separate channel from `shot`

`constellation/opening`, not a method on `constellation/shot`. Both are intents
the app was started with, and they are different things: a share carries a
payload to be read, recognised and kept; an opening carries only an intention,
and the whole response is to put a sheet on screen. Folding one into the other
would have made `shot.dart`'s sentence about itself false.

Both paths are needed and the second is the one that gets forgotten: `pending`
for a shortcut that *started* the app, and a handler for one arriving while it
is already open. Handling only the latter means the first press of a cold start
does nothing — the press that matters most.

**Asking clears it**, exactly as a pending share does, or a rebuild would
reopen the recorder every time the theme changed.

### 5. An unknown word is ignored, not fatal

`Opening.named` returns null for anything it does not recognise, at both ends.
A shortcut pinned by a later build, landing on this one, must be nothing rather
than a crash on a deliberate press.

## Consequences

- The fastest capture in the product is now **long-press the icon, then speak**,
  with the app not running.
- One new `<service>`, guarded by `BIND_QUICK_SETTINGS_TILE` — the system's own
  permission, which is what stops anything else starting it. No new app
  permission of any kind.
- Three drawables and one `strings.xml`. These are the **only** strings on the
  Android side, and they exist because the launcher reads them before the app is
  running; every other word in this product comes from the Rust core or Dart.
- The tile row is absent where the platform cannot answer, which is every
  non-Android surface.
- **Nothing here has been pressed on a real phone.** Verified as far as the
  channel: 9 unit tests, 3 widget tests, and the packaged APK inspected for
  `res/xml/shortcuts.xml` and the `QS_TILE` service.

## A note on how the tests were checked

The first version of *a phone that cannot hold a tile is offered none* set no
mock handler at all, on the reasoning that this is what a non-Android platform
looks like. The call then **never completed**, so the test asserted that the row
had not been drawn *yet* — and a mutation that drew the row for a platform
answering "no" left it green.

It now mocks an explicit `false`, and the absent-platform case is a unit test in
`opening_test.dart` where it can be asserted directly. Recorded because the
failure mode is invisible: a passing test that tests nothing.

## Revisit when

- iOS is picked up. The equivalents there are the **Action Button** (iPhone 15
  Pro and later), a **Control Center control** (iOS 18), and App Intents for
  Siri — all of which the 2023-devices floor makes available, and none of which
  exist because none of the four platform channels do.
- Somebody wants the tile to record directly. The answer is still no while it
  can be pressed through a pocket; a long-press action on the tile would be the
  place to look instead.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
