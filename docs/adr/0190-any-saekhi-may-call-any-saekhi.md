# ADR-0190: Any Saekhi may call any Saekhi

- **Status:** Accepted - 5 Dec 2026. Built in the core, at both boundaries,
  in the app and in the extension; **nothing has run between two real
  phones**.
- **Date:** 2026-12-05
- **Deciders:** the owner. The owner approved Part 4 of the 5 Dec plan
  (`docs/plans/2026-12-05-the-redo-and-sharing.md`, "the hinge"). Asked what
  happens to switches when two of the reader's own phones join, the owner
  answered *"Stay on that phone (Recommended)"*
  (`dec-consents-stay-on-device`). And the owner's rule of 4 Oct 2026 holds:
  when two devices meet, **notify, then tap to sync - nothing moves without
  the tap** (`docs/feature-ledger.md`). Built by Claude.
- **Supersedes in part:**
  [ADR-0069](0069-the-phone-is-the-hub-and-the-browser-calls-it-by-code.md) -
  its hub framing ("the phone is the hub", "the browser calls; the phone
  answers"), §3's paragraph on replay, and §4. ADR-0069 §1 (the code), §2
  (pairing by six digits) and §5 (everything that must be right lives in
  Rust) stand.
- **Builds on:** [ADR-0012](0012-peer-to-peer-and-file-sharing.md) §3
  (pairing before any op), [ADR-0014](0014-widening-the-schema.md) (widening
  the schema), [ADR-0067](0067-projections-fold-in-the-order-things-happened.md)
  (merging both ways converges), rule 4 of `AGENTS.md` (a consent is an op).

## Context

ADR-0069 made the phone the hub. The phone listens, the browser calls it by a
typed code, and nothing else ever calls. That was right while the only other
device was a browser, which cannot listen. It is not right any more:

- **Smart files, group splits and the laptop app** (the 5 Dec plan, Parts 5-7)
  all need one Saekhi app to call another: two of the reader's phones, a phone
  and a tablet, later a laptop. The C boundary had only the listener's half.
  The caller's half already existed in Rust (`brain_wire::link::{find,
  checked_digits, call, take}`), and only WASM exported it.

Reading the link on 5 Dec found three faults, and one more in the app:

1. **A replayed answer moved the caller's cursor.** Under v1 every answer was
   sealed to the same label, so any answer the listener ever sealed opened for
   any later call. Someone on the same Wi-Fi could record one answer, drop the
   caller's next call, and play the old answer back. The caller then moved its
   cursor into its own log by its own call's page - past ops the listener never
   received, and would never be sent again. 200 a page and 25 rounds a reach:
   up to about **5,000 of the caller's own ops**. ADR-0069 §3 said a replay
   gains nothing. That was true of a replayed *request* only.
2. **No schema number.** A page carried ops and nothing said which build wrote
   them. Two phones updated on different days would either refuse each other
   (a field the older build does not know fails to decode) or, worse, take the
   ops and drop the new field without a word. A widening step adds fields with
   `#[serde(default)]` (ADR-0014), so a newer op often *does* decode on an
   older build, with the new field gone. Once merged and passed on, it is gone
   for good: ops are never rewritten (rule 1).
3. **Every op crossed, consents included.** A browser's `DriftingAllowed`
   reached the phone. A phone's `SignalAllowed { messages }` or `ActingAllowed
   { busy_replies }` would reach a second phone, whose core would then say yes
   to reading its notifications and replying for the reader. Two phones could
   answer the same message.
4. **The wrong address on a hotspot.** The app took the first private IPv4 it
   found (`core/link.dart`). On a phone sharing its hotspot with mobile data
   on, that can be the carrier interface's 10.x address (`rmnet`, `ccmni`),
   which nothing on the hotspot can reach. A hotspot is how two students on a
   campus Wi-Fi that isolates clients meet at all.

What turned out not to matter:

- **The pairing.** Numeric comparison, the commitment, the six digits and the
  key derivation were sound. They are unchanged, and the label that feeds them
  stays `constellation/link/v1`, so no code, no six digits and no key changes.
  A browser paired in September stays paired.
- **Users on v1.** There are none outside this project. The extension moves to
  v2 in the same change.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Any Saekhi may call any Saekhi; one list of peers** (chosen) | Two phones, a tablet and later a laptop on one protocol; pins are already mutual, so nothing new to agree | Joining two apps makes their records one, for good, and both screens have to say so |
| Keep the phone as hub, and let it relay | The browser changes nothing | Two phones have no hub; a laptop would wait on a phone being open |
| **Gate on the schema number** (chosen) | No build ever takes an op it would keep only part of | An older device waits for an update to get the newer one's changes |
| Gate on whether the page decodes | Simplest | A widened op decodes on an older build and loses its new field, silently and forever |
| Refuse any difference, as server sync does (I-12) | Safe | Two phones updated a day apart stop catching up at all, in both directions |
| **Bind each answer to its call's nonce** (chosen) | A replayed answer does not open; nothing to keep between calls but a ticket | Sealed bodies change, so v1 and v2 cannot talk |
| A counter or a time in every page | Also stops replay | A counter is state a service worker loses every thirty seconds; a time needs both clocks right |
| **Switches that let a device read or act stay on it** (chosen, the owner) | A yes is given in front of what one device can do, and stays there | What already crossed under v1 is not undone |
| Every op crosses | One record, no exceptions | A browser's yes switches on a phone's reading |
| Switches cross and the other device asks again | The reader sees it | A question nobody asked for, on a device they may not be holding |

## Decision

### 1. Any Saekhi may call any Saekhi

One device shows its code and listens. The other types the code and calls. A
browser can only call. A phone or a tablet can listen, and since v2 can call
too. **Nothing in the core knows which device is which**: the same `call`,
`answer` and `take` serve every pair.

### 2. One list of peers, and pins are mutual

Each app keeps one list of the devices it has pinned: key, name, kind, role,
and the two cursors. The key two devices use comes from HKDF over both public
keys (the info is the label, the caller's key and the listener's key), so a pin
made by showing the code is as good as one made by typing it. Either device may
call the other later. Only the caller keeps cursors.

The device that showed its code pins only the key whose digits its screen
drew. *They match* hands back those digits and that key, so a device that
says hello between the frame and the reader's tap is not pinned; the sheet
says nothing was paired and shows what is asking now.

The one role today is **the reader's own device** (`own`), and only an own
device may exchange ops.

### 3. Link v2: every page carries its schema, and the number decides

Inside the sealed bodies, a call is `{"schema", "after", "ops"}` and an answer
is `{"schema", "took", "ops", "through", "more"}`. Surfaces never build these;
they carry sealed base64.

The listener decides by the number alone:

- **The same schema:** it merges the call's ops and answers with its own page
  after `after`, minus the ids it was just sent (`took: true`). Both devices
  learn everything.
- **The caller is older:** it brings the caller's ops forward
  (`migrate::migrate`), merges them, and sends none of its own back (`ops: []`,
  `through: after`, `more: false`, `took: true`), because its own ops may
  carry what the older build cannot keep. The newer device learns the older one's changes.
  The older one learns that it is behind: `held: "theirs"`, *"The other device
  has a newer Saekhi. Update Saekhi on this device to get its changes."*
- **The caller is newer:** it merges nothing, and still answers with its own
  page (`took: false`). The newer caller brings that page forward and takes
  it, keeps its own cursor where it was, and calls again only for the
  listener's pages (`more` is the answer's alone). It is told `held: "mine"`,
  *"The other device has an older Saekhi. Update Saekhi there to give it this
  device's changes."*

The caller adds two refusals of its own. An answer from a newer schema that
carries ops is refused whole. An older build that claims `took: true` is not
believed. A newer answer never moves the caller's cursor into the listener's
log. The core tells the caller what is held; the listener just answers.

**Why the number, and never "did it decode":** a decode that succeeds can still
have lost a field, and in an append-only log a lost field cannot be put back.

### 4. An answer opens only for the call it answers

A call is sealed with associated data `EXCHANGE‖"/call"`. An answer is sealed
with `EXCHANGE‖"/answer"‖call_nonce`, where `EXCHANGE` is
`constellation/link/v2/exchange` and `call_nonce` is the call's own 24 random
bytes. The caller keeps a **ticket** - the call's nonce and both cursors, no
secret - until the answer comes, and hands it to `take`. An answer recorded and
replayed against a later call does not open.

On any refusal nothing is merged and no cursor comes back, so the old ones
stand. A cursor moves only past ops the other side took. `brain_link_take`
writes what it took to disk **before** it returns the cursors, as
`brain_link_answer` already did for the listener.

**A write that fails stops the handle.** The core merges a page into memory
and then writes it. If the write fails - a full disk - those ops are in memory
and not on disk. A retry would find them already held, take nothing, and move
the cursor past them, and once the app closed they would be gone. So a failed
write poisons the handle, as a caught panic does (ADR-0084): it lets go of its
file at once and refuses every later call. No cursor came back from the failed
call, so the surface keeps the old ones, opens a new handle that replays only
what reached the disk, and the old cursors ask for the rest again.

**So does any call that fails after the session took ops.** A failure tells
the surface that nothing was kept, so a handle whose session took ops anyway
is in the state a failed write leaves. `Brain::failed` in `crates/ffi` checks
this for every call, in `answering()` and in `brain_load`: if the session
holds more ops than when the call began, the handle is poisoned, whether it
has a file or lives only in memory (`brain_new`). A failed write through
`Brain::persist` - an append, a merge, an import, either half of the link - is
the usual case. The one other path known to reach it is a stored log in which
two ops claim one position, refused part way through `brain_load`. The rest -
a merge refused part way, a reply from the core that would not decode - are
guarded against, not seen. A call refused before anything went in leaves the
handle as it was.

**The app tells a full disk from a panic.** Only a failed write's error ends
*"open a new one, which replays what reached the file"*, and `Brain` keeps
those words (`BrainPoisoned.unwritten`; `outOfSpace` when they say `os error
28`). The view (`core/view.dart`) replaces a stopped core either way, but only
a panic, or another failure after taking ops, uses up the one restart a run
gets; a second of those ends on the failure screen. A failed write is a full
disk, not a log that leads the core into a panic, so it is reopened every
time. If the reader had just done something (`act`, `withParty`), the foot of
the screen says *"This phone is out of space, so what you just did was not
kept. Free some space, then try again."*, or for any other failed write
*"This phone could not save what you just did, so it was not kept. Try
again."* (*tablet* on a tablet). After a failed write the new core starts
nothing that writes on its own - taps from the notification shade, the
party's sync - so on a disk that stays full it is reopened only when somebody
did something or another device calls: the listener still starts, and a
paired browser's own catch-up calls every 15 minutes, each call reopening the
core at most once. That is bounded, not a loop. When a link call finds the
core stopped, the view asks for a frame and replaces the core on it, rather
than at the reader's next tap.

Neither half of the link shows the core's own words for a stop, and **only a
full disk (`os error 28`) is told to free space**: a write can fail for other
reasons, and freeing space would not help those. A listener whose core
stopped answers 503: *"this device is out of space - free some space on it,
then try again"* on a full disk, *"this device could not save what came - try
again"* after any other failed write, and *"Saekhi is starting again on this
device - try again once it is open"* after a panic. The calling app says
*"The phone is out of space. Free some space on it, then try again."*, *"The
phone could not save what came. Try again."* or *"The phone is starting
Saekhi again. Try again once it is open."* A caller whose own take could not
be written says *"This phone could not save what came. Free some space, then
tap Catch up again."* on a full disk and *"This phone could not save what
came. Tap Catch up again."* otherwise, or after a panic *"Saekhi stopped part
way and is starting again. Tap Catch up once it is open."* Pairing, typing a
device's new code, or a catch-up whose core stopped before anything came,
says *"This phone is out of space. Free some space, then try again."*,
*"Saekhi could not save on this phone just now. Try again."* or *"Saekhi
stopped part way and is starting again. Try again once it is open."*, since
nothing came and the next step is not Catch up.

**The extension does the same in its own way.** A brain whose `putOp` fails,
or whose `linkTake` or `import` threw after its head moved, is let go
(`letGo` in `background.js`). It leaves the cache, so the next wake replays
IndexedDB, and it is **dead**: every write asks `alive` first, so a handler
still holding it - a save between two writes, a review - writes nothing more
with it and says *"a save just before this one failed, so this was not kept.
Try again."* Leaving the cache alone was not enough: the old brain kept
writing while a new one woke from the disk, and two brains hand out the same
positions. And `putOp` adds, never puts: an op at a position already on disk
fails out loud instead of replacing the one there.

### 5. Switches that let a device read or act stay on that device

The owner's rule. `OpKind::stays_on_device()` answers it, with no wildcard arm,
so a new switch has to say which it is. **These stay:** `WatchingAllowed`,
`CatchingAllowed`, `SignalAllowed`, `ActingAllowed`, `FocusAllowed`,
`DriftingAllowed` and `ConnectorAllowed` - a withdrawal stays where the grant
did. **These carry over:** `ObservingAllowed`, `AdaptingAllowed`,
`AskingAllowed`, `SharingAllowed`, `ScrollWatchSet` and every other op. They
are settings about the reader, not switches on what one device may do.

A device never pages a switch that stays, and drops any that arrives from a
build that did not leave it out. The op is still an op in its own device's
log, auditable a year later (rule 4). No op's shape changes, so it is not a
schema change.

Three are borderline, recorded here and left as the plan says, each the
owner's to move: `ScrollWatchSet` (ADR-0157 calls it "a consent as much as a
setting", and it lets the phone notice time in other apps); `AskingAllowed`
(it sends cited passages to the reader's own AI, with a key kept only on that
device); and `ObservingAllowed` (the app's own screens noticing how the reader
studies).

### 6. Joining two apps' records is final

Ops are never deleted (rule 1). Once two apps have caught up, each holds the
other's whole record, and nothing can take it back. Forgetting a device stops
the next exchange, and the next page of one already running: the pin is asked
for before every page and again before an answer is taken, so an answer that
was out when the reader tapped *Forget it* is left untaken. Forgetting it and
pairing the same device again while a catch-up runs stops that catch-up too.
The key is the same, but the pin is new, told apart by when it was made
(`Peer.at` in the app, a `pairing` mark the extension stores at every *They
match*). So the old run takes nothing more and writes nothing onto the new
pin, whose cursors start again from nothing. The app says *"That device was
paired again part way through. Tap Catch up to start over."*, and the browser
*"This phone was paired again while this try ran, so the try stopped."* What
crossed stays. So **both screens say it before *They match***: *"Both records become
one. This can't be undone."* The link is for the reader's own devices, never a
friend's phone. Pairing a browser shows no such warning: its record has always
been the phone's too (ADR-0069).

### 7. Two apps catch up by tap

By the owner's 4 Oct rule. The device that joined catches up once, right
after its *They match*. After that two apps catch up only when the reader taps
*Catch up*: pages of 500, at most 25 rounds a tap, both ways in one tap. The
device that joined knows where the other is and offers *Catch up* at once. The
device that showed its code learned a key but no address, so it offers *Type
its code* until its reader has typed the other's code there once. A device
that has an address offers *Type its new code* when the last catch-up may not
have reached the device it paired with (`Peer.unreachable`): nothing answered
there at all - no socket, no reply in time - or, for a device reached before,
what answered did not know this device (403) or sent what did not open. A
network that changes can give the old address to something else: an address
handed out again, or two of the reader's devices swapping which one shares
the hotspot. So that 403 says both ways out: *"Something at the
phone's address does not know this device. If its code has changed, type the
new one. If it forgot this device, forget it here and pair the two again."*
For a device never reached, a 403 means its reader has not tapped *They
match* yet, and says that instead. An older build, a full disk or a busy
device answered from the address this device already has, and a new code
would not help.

**The browser keeps reaching the phone on its own** every fifteen minutes and
after a save. It has done so since September, before the rule was said, and it
is what a reader pairs a browser for. Changing it is the owner's call, not this
ADR's.

### 8. v1 is answered with a refusal by name

Nobody uses v1, and the extension moved in this change. A listener answers
`/link/v2/{hello,reveal,exchange}` and refuses `/link/v1/*` before reading the
body (HTTP 426), saying the other device needs an update. Left to the core, a
v1 body would only say *did not open*, which sends a person looking for a
stranger on their network when what they need is an update. The extension
reads a 404 or a 426 as *"Update Saekhi on the phone"*. A 403 to an exchange
means the phone does not have the browser paired - not confirmed there yet, or
forgotten there - and the browser cannot tell which, so it says both remedies.

**The browser never shows the phone's own words.** They are written for
whichever device called, so *this device* reads as the browser. `refusal` in
`background.js` words each answer itself: a 403 to a reveal is *"Another
device asked the phone at the same moment. Nothing was paired. Try again."*, a
423 *"The phone is not showing its code. On it, open You, then Your devices,
and tap Show my code."*, a 408 *"The phone gave up waiting for what this
browser sent. Try again."*, a 503 *"The phone could not answer just now. Try
again in a moment."* - except the phone's fixed answer for a full disk, which
is *"The phone is out of space. Free some space on it, then try again."*,
because the phone's own screen says nothing about a call it was not looking
at and the browser asks again every quarter hour - and any other status the
bare number, *"The phone answered 400."* No answer from the listener carries
an exception's text either: the two core refusals a caller words - a call
that did not open, ops this build could not bring forward - go out in fixed
words of the listener's own (400), and anything else a step cannot read or
use as *"that call could not be read"*. The core's message can carry a
parser's text about the body, so it never goes out as it is. The calling app
tells those three from its own side, since it was what it sent that the
other could not use: *"The phone could not open what this tablet sent: it
was changed on the way, or it is not the device this one paired with.
Nothing was taken."*, *"The phone could not read this tablet's changes, so it
took none. Update Saekhi on both."* and *"The phone could not take what this
tablet sent. Try again."*

The listener runs whenever the app is open, so anything on the same Wi-Fi can
dial it. **It decides who may be heard before it reads a body**: a path it
does not have (404), a hello or a reveal while its code is hidden (423), and
an exchange from a key it has not pinned as an own device (403) are refused
unread. It reads at most 64 MiB of one request (413), far above a sealed page
of 500 ops, whether the length is declared or the body arrives in chunks. Each
step checks again once the body is in.

**It reads only so much, for only so long.** A body has 30 seconds to arrive
(`linkPatience`); one that stops short of the length it declared is let go
then, with a 408. At most four bodies are read at once (`linkBodiesAtOnce`),
**and at most two from one address** (`linkBodiesPerAddress`); past either a
call gets 503, *"this device is taking other calls - try again in a
moment"*, before a byte of it is read, so a crowd can make it hold four times
64 MiB and no more. The pre-read gate alone did not bound this: a key seen in
a header on the Wi-Fi passes it. Two from one address keeps one device on the
Wi-Fi that sends slowly from holding all four places. Two rather than one,
because the rule counts addresses, not callers: each of the reader's callers
waits for its last answer before it sends again - a hello before its reveal,
one page after another, the browser's reaches one at a time - but two of
them can share an address, as the browser and the app on one laptop will, or
the browser pairing while its own catch-up runs. A third at once from one
address is told busy and asks again later. Somebody with two addresses on the
same network can still keep the link busy for as long as they keep at it; so
can anybody who jams the Wi-Fi itself, and the link adds nothing to that. An
answer is waited for only as long as a body may take to arrive: a device that
left the Wi-Fi mid-answer gives its place back then, not when the network
gives up minutes later. A v1 body is dropped as it arrives,
not drained, because a drain waits with no deadline. The calling app says
*"The phone is busy with other calls. Try again in a moment."* for the 503,
and *"The network was too slow, so the phone stopped part way. Try again."*
for the 408.

### 9. The core chooses which address a code carries

`pick_address` in `crates/link`, reached by `brain_link_pick` (C only - a
browser never shows a code). It never picks loopback, anything outside 10/8,
172.16/12, 192.168/16 and 169.254/16, or an interface whose name starts with
`rmnet`, `ccmni`, `pdp`, `ppp`, `tun`, `v4-`, `clat`, `dummy` or `wwan`. Of the
rest: the hotspot (`ap`, `swlan`, `softap`, `bridge`), then networks joined
(`wlan`, `eth`, `en`), then tethering (`p2p`, `rndis`, `usb`), then any other
name, with a 169.254 address last whatever it is on. Within one rank, 192.168
before 172.16 before 10, and a tie keeps the order it was given in. An
interface name is a fact about Android that Dart has no business ranking.

### 10. A friend's device, later, gets its own label

When friends' devices come (smart files, splits), they pair under their own
HKDF labels, not `to-listener` and `to-caller`, and their own role. Not built.

**The labels are not the gate.** They are constants in public code, expanded
from the shared secret that both paired devices hold, so a changed friend app
could expand `to-listener` and `to-caller` itself and seal a record exchange.
Labels only keep an honest friend app from sealing one. What refuses it is the
listener's role check (`LinkKeeper.mayExchange` in `core/link.dart`): only a
key filed as an own device may exchange. If a friend's key must be unable to
open a record exchange even when a surface files it wrong, record exchange has
to be bound to something only the reader's own devices hold - an own-device
identity key, or a record secret handed over at own-pairing. That is for the
friends' ADR.

### 11. Dart still opens the sockets

ADR-0069 §5 stands, and so does `dec-rust-wherever`: every rule, format and
check is in Rust. Dart opens sockets, keeps the key and the list of peers, and
draws. The extension does the same in JavaScript.

## Consequences

**What this makes easy.**

- Two of the reader's phones, or a phone and a tablet, pair by code and six
  digits on one Wi-Fi or one hotspot, and catch up by a tap, with no server.
- A laptop app later is one more caller and listener: it needs no link v3.
- One phone updated a week before the other loses nothing. The newer one takes
  the older one's changes; the older one says it needs an update.
- A replayed answer moves nothing.

**What it costs.**

- **The first join refolds.** Taking a whole second record folds everything
  again in time order (ADR-0067): 577 ms for 100,000 ops natively, best of
  three, and a mid-range phone two to four times slower. Once per join, on a
  tap.
- **An older device waits for an update** to get the newer one's changes.
- **A newer caller sends some ops back later.** With `took: false` it keeps its
  own cursor, so the ops it just took from the older device go back to that
  device once it is updated. Harmless: merging is idempotent by id.
- **History cannot be undone.** Under v1 every switch crossed. A
  `WatchingAllowed` or `DriftingAllowed` granted in the browser before today
  may already sit in the phone's log, and the phone's `Companion::may_watch`
  may read it as the phone's own grant (I-20). `stays_on_device` stops new
  crossings only. Honouring only a switch recorded on this device would close
  it; that is a real design decision, for its own ADR.
- **Server sync does not filter switches.** `core::sync` (I-12) knows nothing
  of `stays_on_device`. If two devices ever sync through the server, switches
  would cross that way. Only the link filters them.
- **A mistyped party code now says "check it against the other device"**: the
  typo and not-a-code sentences are shared with the link.
- **What a full disk refused is gone, and the reader does it again.** The
  core is reopened and the app goes on, and the reader is told what they just
  did was not kept; nothing keeps it to try later. A write nobody asked for
  just then - a tap on a notification, recorded as the app opens - is
  reopened without a word.
- **A full disk is told from a panic by the core's words.** The app looks for
  the end of `Brain::persist`'s error, *"replays what reached the file"*. If
  that sentence changes, a full disk counts as a panic again: the first is
  replaced and the second ends on the failure screen, which speaks of the core
  stopping, not of a disk. `app/test/walk_full_disk_test.dart` fills the disk
  under the real app twice in one run, and fails if that happens.
- **A failure after taking ops that is not a write counts as a panic.** It
  uses up the one restart a run gets and is worded as Saekhi starting again.
  None is known to happen through the app's calls today: the one real path
  found is `brain_load`, which the app does not call.

**What it forecloses.**

- Joining the records of two different people. A friend never joins records;
  a friend gets a different label and role, and the listener's role check
  refuses it a record exchange (§10).
- A device taking an op written by a build newer than its own.
- A v1 device talking to a v2 one.

**What is not proven.** Nothing here has run between two real phones. In
particular:

- **The app's own listener and caller have run only in host tests**: two
  cores over a localhost socket (`app/test/link_core_test.dart`), on no phone
  and no emulator. The browser was paired in a real Chrome only with a
  stand-in phone, a Node server over the WASM core
  (`extension/test/pairing.cjs`), never with the app.
- Real hotspot routing.
- The interface names phone makers use. A hotspot named `wlan1` ranks with
  networks joined, and then the address range decides.
- A Wi-Fi Android has marked "no internet": whether local traffic still goes
  over it.
- **Android 17 (API 37)** makes `ACCESS_LOCAL_NETWORK` a runtime permission, in
  the Nearby devices group, for apps that target it. The app targets 36
  (`flutter.targetSdkVersion`) and declares the permission, which an app with
  `INTERNET` holds implicitly below 37. It requests nothing at runtime. Moving
  to 37 needs that request, asked in context before *Show my code* or *Join a
  device*.
- Whether the first join's refold is felt on a phone. ADR-0067's number is
  from a development machine; nothing was measured on a phone for this ADR.
- **A full disk on a phone.** Every full-disk test runs on a Linux host, with
  the log's descriptor swapped for `/dev/full`. That a phone's error says `os
  error 28` too, which is what tells the reader *out of space* rather than
  *could not save*, is from the platforms' error numbers, not from a run.

**Tests:** `link::tests::{a_reply_opens_only_for_the_call_it_answers,
a_v1_message_does_not_open_on_a_v2_device,
what_was_paired_before_v2_still_reads_and_keeps_its_keys,
the_hotspot_address_is_shown_before_the_carriers,
a_carrier_vpn_or_loopback_address_is_never_shown}`;
`wire/tests/link.rs::{two_apps_pair_and_end_up_holding_the_same_ops_either_way_round,
a_replayed_answer_is_refused_and_moves_no_cursor,
an_older_device_gives_its_ops_and_waits_for_the_newer_ones,
a_newer_device_takes_the_older_ones_and_keeps_its_own,
an_answer_from_the_future_carrying_ops_is_refused_whole,
a_switch_that_reads_or_acts_never_crosses_the_link,
the_core_picks_the_address_a_code_carries_from_everything_the_surface_found}`;
`core::op::tests::a_switch_that_lets_a_device_read_or_act_stays_on_it_and_settings_carry_over`;
`ffi::{a_taken_answer_is_written_through_before_the_cursors_come_back,
a_call_that_fails_after_taking_an_op_stops_the_handle_and_lets_go_of_the_file,
a_memory_only_handle_stops_too_when_a_call_fails_after_taking_an_op,
a_load_refused_part_way_stops_the_handle_and_one_refused_at_the_start_does_not,
the_c_and_wasm_boundaries_return_identical_bytes}`, and on Linux, where the
log's descriptor is swapped for `/dev/full`,
`ffi::{a_write_that_fails_stops_the_handle_and_a_new_one_holds_only_what_reached_the_file,
a_take_that_could_not_be_written_is_asked_for_again_rather_than_skipped}`;
`app/test/link_test.dart` (among them *a core stopped part way is worded for
the reader, never in the core's own words*, *a stopped core is told in words
for what the reader was doing* and *a row from a pin forgotten and made again
is not written over the new one*); `app/test/link_core_test.dart`
(among them *They match pins only the device whose digits the reader saw,
never one that said hello after*, *forgetting a device after one page of a
catch-up stops the next page, and nothing written here since goes to it*,
*pairing a device again while a page is out leaves the new pin as it was
made, and takes nothing*, *the listener refuses before reading…*, *a body past
the cap is refused…*, *a body that stops short of the length it declared is
let go at the read deadline*, *no more bodies are read at once than the cap…*,
*a call that opens but is not a page of ops is refused in plain words,
without the parser's*, *a call the other device could not use is told from
this side, in plain words* and *a device reached before that no longer knows
this one is offered a new code, and both remedies are said*, and on Linux
*one address is read at most two bodies at a time, so a slow sender cannot
hold every place* (it calls from 127.0.0.2, which is loopback only there), *a
listener that cannot write what came answers 503 in plain words…*, *a
catch-up whose take cannot be written here says so plainly…*, *pairing, or
typing a new code, on a core already stopped asks for it to be replaced, in
words for that step* and *a catch-up on a core already stopped says so in
words for a stop, not for what came*); `app/test/devices_test.dart` (the warning on
both screens, the true next step whichever reader taps *They match* first, and
*a device reached before that refuses this one offers its new code, and says
both ways out*); on Linux `app/test/walk_full_disk_test.dart` (*a write a full
disk refuses is said to be not kept, and the app goes on each time rather than
stopping*, through the real app); `extension/test/worker.cjs` (among them *no
op on disk was overwritten*, *a second op at a position already on disk is
refused, in words*, *a phone forgotten and paired again while a reach waits
keeps the new pairing as it was pinned*, *a phone not showing its code says
where Show my code is on the phone*, *a 503 says the phone could not answer
just now, and none of its body*, *a phone out of space says so, in the
browser's words* and *a reach waits for a save still being written, and moves
no cursor past it when that write fails*) and `pairing.cjs`. Invariants I-51 and I-85.

## Revisit when

- Two real phones fail to pair or catch up on a hotspot, or show an interface
  name the picker ranks wrong.
- The app's target SDK moves to 37.
- Friends' devices are built (smart files, splits): then the friend label and
  role of §10, and whether record exchange needs binding to something only the
  reader's own devices hold.
- The owner moves a borderline switch (§5), or wants the browser's own
  catch-up to wait for a tap too (§7).
- Two devices sync through the server: then `core::sync` needs
  `stays_on_device` as well.
- A switch from before v2 is found deciding something on a device it was not
  granted on.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
