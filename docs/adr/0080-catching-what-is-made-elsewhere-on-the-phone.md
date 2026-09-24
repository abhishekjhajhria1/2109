# ADR-0080: Catching what is made elsewhere on the phone

- **Status:** Accepted. **Screenshot half superseded by
  [ADR-0083](0083-a-screenshot-arrives-by-share-like-a-message.md)** on
  23 Sep 2026, and removed from Android the same day; the clipboard half stands
- **Date:** 2026-09-20
- **Deciders:** the owner, asked directly whether this should reach the whole
  phone or only the app, having been shown that the whole-phone version breaks
  a written product rule. The answer was *"the screenshots and clipboard of the
  whole phone with the user's permission"* — reaffirmed after the objection was
  put, which makes it a decision rather than an oversight
- **Builds on:** [ADR-0027](0027-perception-at-the-edge-meaning-in-the-core.md)
  (a screenshot becomes lines and boxes at the edge, meaning in the core),
  [ADR-0057](0057-observing-behind-a-first-start-ask.md) (why a second consent
  is a second op), [ADR-0076](0076-capture-from-outside-the-app.md) (the share
  sheet, the tile, the shortcuts)

## Context

The fastest capture this product has is the share sheet: screenshot something,
press Share, pick Constellation. It works, it is built, and it is four taps
after the thing you wanted to keep has already happened.

The ask was to remove those four taps — to offer, at the moment a screenshot is
taken anywhere on the phone, to keep it; and to do the same for whatever was
last copied.

**This collides with a permanent product refusal**, stated in
`WHAT-WE-ARE-BUILDING.md` and as rule 4 of `AGENTS.md`:

> **No ambient capture.** Nothing is recorded without an explicit user action.

The collision is real and the resolution is not a word game, so it is written
out below rather than assumed.

### What the platforms actually permit

This decided more of the shape than the product argument did.

| | Android (minSdk 33) | iOS |
|---|---|---|
| Screenshot taken **in our app** | `Activity.registerScreenCaptureCallback` (API 34); below that, nothing | `userDidTakeScreenshotNotification`, every version |
| Screenshot taken **anywhere** | `ContentObserver` on `MediaStore.Images` + `READ_MEDIA_IMAGES` | **No API. None.** Not restricted — absent |
| Clipboard, **foreground** | `ClipboardManager.getPrimaryClip()` | `UIPasteboard.general`, with a system banner |
| Clipboard, **background** | **Blocked since Android 10.** Foreground app or the default IME, nobody else | **Blocked.** From iOS 16 a read the reader did not initiate raises a system prompt |

So "the clipboard of the whole phone" is not a thing either operating system
will sell. What is available is *the clipboard, read when the reader brings
this app to the front* — which is still the whole phone's clipboard, just
sampled at a moment the reader chose by opening us.

And the screenshot half is **Android-only by construction**. iOS gets the
in-app case and the share sheet and cannot be given more by anybody.

## Options considered

| Option | Pro | Con |
|---|---|---|
| In-app screenshots only | No permission, identical on both phones, rule 4 untouched | Misses almost every screenshot worth keeping. Most happen in a PDF reader or a question bank, not in us |
| **Whole phone, behind a per-source grant** | What was asked for. The four taps go | Needs `READ_MEDIA_IMAGES` — the all-photos dialog, at install-time trust cost. Android and iOS now differ |
| Whole phone, no grant | Fewest screens | Never considered seriously. Consent that is not in the log is consent nobody can audit |
| Accessibility service | Would see the clipboard everywhere | A keylogger with a use case. Play Store policy would refuse it and they would be right |

## Decision

### 1. It is caught, not captured — and the distinction is load-bearing

Rule 4 says nothing is **recorded** without an explicit user action. What this
does is:

1. Notice that a file appeared in `Screenshots/`, or that the clipboard holds
   something new.
2. Offer it.
3. **Record nothing at all unless the reader taps Keep.**

The image is not read, not hashed, not OCR'd and not written to the log until
that tap. `brain_read_shot` is not called. No op is minted. A screenshot the
reader ignores leaves *no trace anywhere* — the offer expires and the app has
forgotten it.

So the explicit user action rule 4 demands is the tap on Keep, and the thing
before it is an offer, which is the same thing the companion has always been
allowed to do. **Taking a screenshot is itself a deliberate act**, which is why
this is a defensible place to offer and why watching, say, the notification
shade would not be.

This paragraph is the whole justification. If a future change starts reading
the image before the tap — to show a smarter preview, to pre-match concepts,
to decide whether it is worth offering — **that change breaks rule 4** and
needs its own ADR saying so out loud.

### 2. A new op, per source, defaulting to off

```rust
CatchingAllowed { source: Catch, granted: bool }
enum Catch { Screenshot, Clipboard }
```

**Not folded into `WatchingAllowed`.** That op already means "signals from
outside the app, which also need a system permission", which is a close enough
description that folding was tempting. It is exactly the mistake ADR-0057
named: a reader who granted watching months ago would have silently granted
access to their photo library on upgrade. A grant must never widen under
somebody who is not looking.

**Per source, for the same reason.** Screenshots and the clipboard are
different intrusions — one needs the photo library, the other sees passwords
people paste. Saying yes to the first must not say yes to the second.

Absence of an op is `false`, both sources, as with every consent in this log.

### 3. The system permission is asked for second, and never at launch

The op is recorded first, from a screen that says in words what will happen;
the Android runtime permission is requested after. A reader who grants the op
and refuses the permission gets a row that says the phone is not allowing it —
not a silently dead feature, which is what every one of these looks like when
it is wired the other way round.

Withdrawing is one tap and it stops the watcher immediately. **The system
permission is deliberately not revoked with it** — this app cannot revoke a
permission, and pretending otherwise would be a lie. The screen says where to
do it.

### 4. It never runs invisibly

While the screenshot watcher is on, Android shows a low-priority notification
saying so, and it is the way to turn it off. This is the same arrangement as
the microphone in ADR-0074, for the same reason: a thing that watches you and
does not say it is watching you is the whole of what people are afraid of.

### 5. A caught screenshot rejoins the existing path exactly

The offer hands a `content://` uri to the same `constellation/shot` channel the
share sheet uses. `readShot` → `brain_read_shot` → the review sheet the reader
already knows. **No second pipeline**, no second review screen, no second way
for a screenshot to become a capture. The only new code is the noticing.

## Consequences

**Easy:** the capture this product is fastest at becomes free. The share-sheet
path stays, untouched, for readers who refuse the grant and for every iPhone.

**Hard, and named:**

- **The two phones now differ**, and the app has to say so rather than
  offering a switch that does nothing on iOS. `catching.dart` asks the host
  what it can do and draws only that.
- **`READ_MEDIA_IMAGES` is an all-photos dialog** and it is the single largest
  trust cost this app has ever asked for — larger than the microphone, which at
  least is obviously momentary. Android 14's `READ_MEDIA_VISUAL_USER_SELECTED`
  does not help: a reader picking photos by hand is slower than the share sheet
  it was meant to replace.
- **This is the first thing in the product that watches while not being
  used.** Everything before it ran because somebody opened it.

**What it forecloses:** the clean claim, previously true, that this app reads
nothing it was not handed. The honest version now is *reads nothing without a
recorded grant, and records nothing without a tap* — which is weaker, and is
the price of the feature.

## Revisit when

- Play Store review objects to `READ_MEDIA_IMAGES` for this use. It is a
  defensible use and it is also exactly the kind of thing that gets rejected by
  a reviewer with a checklist.
- Anybody proposes reading a caught image before the tap. That is not a tweak.
- iOS ever ships a screenshot API. Then the parity gap closes and the
  `catching.dart` branch for it goes.
