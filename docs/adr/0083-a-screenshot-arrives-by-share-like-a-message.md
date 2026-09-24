# ADR-0083: A screenshot arrives by share, the way a message does

- **Status:** Accepted — not built. Until it is, the code still does what
  ADR-0080 describes
- **Date:** 2026-09-23
- **Deciders:** the owner, choosing between keeping the whole-phone watcher and
  the share sheet after a store-policy review: *"lets just give user an option
  to share screen shot with our app just like it happen in messaging apps"*
- **Supersedes:** the screenshot half of
  [ADR-0080](0080-catching-what-is-made-elsewhere-on-the-phone.md). Its
  clipboard half stands unchanged
- **Builds on:** [ADR-0027](0027-perception-at-the-edge-meaning-in-the-core.md),
  [ADR-0076](0076-capture-from-outside-the-app.md)

## Context

ADR-0080 lets the Android app notice a screenshot taken anywhere on the phone
and offer to keep it. It needs two things a store reviewer reads closely:

1. **`READ_MEDIA_IMAGES`**, the all-photos permission. Google Play's Photo and
   Video Permissions policy lets an app hold it only when broad, frequent
   access to photos is the app's **core** function (a gallery, an editor), and
   only after a declaration form and an access review. Every other app is told
   to use the system photo picker. A study app noticing screenshots is exactly
   what that policy was written to refuse. ADR-0080's own *Revisit when* named
   this risk.
2. **A `specialUse` foreground service** that keeps the watcher alive behind
   other apps, which carries its own Play declaration and a written
   justification a reviewer can reject.

The owner's position (23 Sep 2026) is that **no service is dropped to pass a
review, but the way it is delivered may change.** The service here is *getting
a screenshot into 11x quickly*. The watcher was one way to deliver it. Messaging
apps deliver the same thing another way, and nobody has ever needed a
permission for it:

- **Android.** Take a screenshot and press Share on the preview. The share
  sheet's top row is people and places, not just apps. WhatsApp puts
  *your chat with Mum* there, not just *WhatsApp*. That row is **Sharing
  Shortcuts** (Direct Share): an app publishes share targets and the system
  ranks them by use. Two taps, no permission, nothing running in the
  background.
- **iOS.** The same press shows apps that ship a **Share Extension**. The
  extension draws a small sheet *over the app you were in*, so you never leave
  it: pick, confirm, back to what you were doing.

What was checked and did not matter: the four-tap cost ADR-0080 set out to
remove was measured against the plain share sheet, where 11x sat somewhere in a
row of forty apps. A Direct Share target sits in the first row and moves up with
use, so most of that cost goes away without the watcher.

What did matter: **the first release goes out on a new personal Play account.**
Repeated policy rejections can get an account suspended, and a new account
has no history to weigh against them. The watcher would be the likeliest
rejection in the whole app, on the release that can least afford one.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Keep the watcher** (ADR-0080 as is) | Zero taps after the screenshot | Needs the all-photos permission, which Play grants to photo-core apps only. `specialUse` service review. The largest trust cost the app has ever asked for, and the first thing in the product that watches while not being used |
| Two Android builds: Play without the watcher, a directly distributed APK with it | Nothing lost for anybody who installs from the site | Two manifests, two test surfaces, and a second way to do one thing. The site APK still needs Android developer verification from 2026–27. The owner preferred one way |
| The tile opens the system photo picker | No permission; newest picture shows first | One more screen than sharing, and it starts from 11x rather than from the screenshot. That is the wrong way round for a capture that begins in another app |
| **Share, the way a message is shared** (chosen) | No permission, no background work, nothing to declare, identical in spirit on both phones. The reader's press is the explicit action rule 4 asks for, so the rule is back to its clean form | Two taps rather than zero. iOS needs a new target, an extension, which is new build and signing work |

## Decision

**A screenshot reaches 11x only because the reader shared it.** The watcher
goes.

### 1. Android: a share target in the first row

- 11x publishes a **Sharing Shortcut**: a `<share-target>` for `image/*` in
  `res/xml/shortcuts.xml`, plus one long-lived dynamic shortcut pushed with
  `ShortcutManagerCompat`, labelled **Keep in 11x**. Its usage is reported every
  time a share is kept, which is how the system learns to rank it higher.
- **One target, not one per path.** A capture is not filed by path. The core
  matches it against every concept, so a target named *GMAT Focus* would promise a
  routing that does not happen.
- The intent it sends is the `ACTION_SEND` the app already handles
  (`MainActivity.imageFrom`, the `constellation/shot` channel, `readShot`,
  `brain_read_shot`, the review sheet). **No second pipeline.**

### 2. iOS: a Share Extension

- A new target, **Keep in 11x**, accepting `public.image`.
- It draws one small sheet over the app the reader was in: the image, **Keep**,
  **Cancel**. Nothing is written until Keep.
- On Keep it copies the image into the App Group container
  (`group.com.constellation.constellation`, which exists for the widget), under
  an `Inbox/` folder, and closes. It does not run the core or read the text. An
  extension has a far smaller memory ceiling than the app, and a replayed log
  does not belong in it.
- When 11x next comes to the front, it finds the inbox and hands each file to
  the path a shared screenshot already takes. The file is deleted once the
  capture exists or the reader dismisses it.
- `CFBundleDocumentTypes` and `LSSupportsOpeningDocumentsInPlace` come out of
  `Info.plist`. They were how the app claimed a place in the share sheet, and
  that claim is unverified on a device. The extension is the one way now, and
  keeping both would be two ways. The app does not open documents in place and
  should not say it does.

### 3. What is removed

- `Noticing.kt`, its service entry, and the `specialUse` property.
- `READ_MEDIA_IMAGES` and `FOREGROUND_SERVICE_SPECIAL_USE` from the manifest.
  **An update that no longer declares a runtime permission loses it**, so
  readers who granted it are released from it by the update itself.
- The *Screenshots* switch in You, and the screenshot branch of
  `lib/core/catching.dart` and `Catching.kt` (start/stop of the watcher).
- `POST_NOTIFICATIONS` **stays**: the recording notice (ADR-0074, ADR-0075)
  still needs it.

### 4. What is kept, and why the schema does not change

`CatchingAllowed { source: Screenshot, granted }` stays in `OpKind`. Removing a
variant would make every log that holds one unreadable, and that would need a
migration for a feature that is simply no longer offered. The projection keeps
folding it; **no surface writes one any more, and no host reads it.** A reader
whose log says `granted: true` has a grant that now governs nothing. The app does
**not** write a withdrawal on their behalf. A consent op is the reader's to
write, and an app that edits your consent record for you, even towards *less*,
has stopped being a record.

### 5. Rule 4 is whole again

ADR-0080 weakened the product's refusal to *"reads nothing without a recorded
grant, and records nothing without a tap"*. With the screenshot watcher gone the
only whole-phone reach left is the clipboard, read when the reader opens us,
which is not watching. The sentence in `WHAT-WE-ARE-BUILDING.md` Part 1 and
rule 4 of `AGENTS.md` should say so **when this is built, not before**. They
describe the code, and until then the code still watches.

## Consequences

**Easy:** the app asks for no photo permission at all, runs nothing in the
background for capture, and has nothing screenshot-related to declare to either
store. The share sheet path was already built, and the manifest already calls
its press the explicit user action rule 4 requires; now it is the only path. iOS gains the thing it never
had, a way to keep a screenshot without leaving the app it was taken in.

**Hard:**

- Two taps instead of zero on Android. That is the price, and it is the one
  every messaging app pays.
- The iOS extension is a new target: its own bundle id, entitlement (the App
  Group), provisioning profile, and a memory ceiling to stay under. It needs the
  owner's Apple account and cannot be proved on the Simulator alone.
- The inbox is a second place a screenshot can wait on iOS. It must be emptied
  on success and on dismissal, or it grows without anybody seeing it.

**What it forecloses:** a screenshot kept with no action after taking it. If
that is wanted again, it comes back only with its own ADR, and with the Play
policy question answered first rather than discovered at review.

## Revisit when

- Google Play offers a screenshot-specific capability short of broad photo
  access (e.g. a screenshot callback that reaches beyond the app's own window).
- iOS ships any API that tells an app a screenshot was taken elsewhere.
- The share path measures badly with real readers: if kept screenshots per
  week fall sharply against what the watcher would have offered, that is the
  evidence for reopening, not the tap count in theory.
- Text and links shared from a browser are wanted as captures too. That is a
  natural widening of the same target (`text/plain`) and needs its own
  decision about what a shared link becomes.
