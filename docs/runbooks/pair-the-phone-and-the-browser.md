# Pair your devices: the phone and the browser, or two phones

**When:** the first time you want what you save in the browser to reach the
phone, or two of your own phones (or a phone and a tablet) to hold one record -
and again on any network where the device showing the code gets a new address.
**Time:** about two minutes, once both are built and installed.
**You need:** Saekhi on both devices (or the extension loaded in Chrome), and
both on the same Wi-Fi or one's hotspot.

One device shows a code and listens; the other types it and calls (ADR-0069,
ADR-0190). A browser only ever calls, so with a browser the phone shows the
code. Nothing goes through a server, and nothing crosses until a person has
compared six digits on the two screens.

The file keeps its old name because `extension/test/pairing.cjs` and the
`ship-check` skill point at it.

**Nothing in this runbook has been run between two real phones.** The browser
was paired in a real Chrome with a stand-in phone - a Node server over the
WASM core, on the same machine (below). The app's own listener and caller -
what two phones use, and what a real phone would answer the browser with -
have run only in host tests, on no phone or emulator.

## The phone and the browser

### 1. On the phone: show the code

Open **You → Your devices** and tap **Show my code**. It shows an
eight-character code and the address it points at.

Leave it showing. **The phone answers a pairing request only while its code is
shown** - and only while the app is in front of you at all, because Android
stops background servers and iOS will not accept connections for an app you
are not looking at. *Hide my code* stops it.

If it says the phone is not on a local network, join the Wi-Fi the computer is
on. Mobile data has no address a browser on your desk can reach.

### 2. In the browser: type it

Open the extension, then **Tune this → Your phone**. It says *"On your phone,
open Saekhi and tap You, then Your devices, then Show my code."* Type the code
and press **Pair**.

The code is an address, not a secret: it carries the phone's IPv4 address and
which of the eight ports from 47310 it bound, plus a check that catches almost
every typo. A mistyped code says so rather than failing to connect. If the
phone's code is not showing, the browser gives the phone's own words: *"This
device is not showing its code - open Your devices on it and tap Show my
code."*

### 3. Compare the six digits

Both screens now show six digits. **They have to be the same, character for
character.**

- Same on both: press **They match** in the browser and **They match** on the
  phone. Each side pins the other's key, and that is the pairing. The browser
  says *"Paired with your phone. It will be reached when it is open on this
  network."* The phone says *"Paired with the browser. It catches up on its
  own while Saekhi is open here."*
- Different: press **They do not**. Nothing is pinned. Two different numbers mean
  something else answered, and the thing to do is try again on a network you
  trust.

### 4. Send and receive

Press **Send and receive now** in the browser. It says what crossed: *"Reached
your phone: sent 12 entries, took 3 entries."* After that the browser tries
the phone every fifteen minutes and after every save, and fails quietly
whenever the phone is not open. That is the browser's own habit, older than
the tap rule below, and ADR-0190 keeps it.

At rest the popup names the phone, its address and when they last met. If the
last try reached nothing, it adds *"The last try did not reach it."* If the
phone answered and said no, it says why instead of *"Everything you save
crosses…"*, because nothing crosses until that is put right.

## Two phones, or a phone and a tablet

**Read this first.** Joining two apps makes their records one: each ends up
holding everything the other has. **It cannot be undone** - ops are never
deleted (rule 1). Both screens say so before you confirm: *"Both records become
one. This can't be undone."* Join only devices that are yours. Never a friend's
phone.

### 1. On one: Show my code

Open **You → Your devices** and tap **Show my code**. Leave it showing.

**On a hotspot, the phone sharing the hotspot shows the code.** Its hotspot
address is the one every device on that hotspot can reach. The core picks that
address first and never shows the carrier's own address (`rmnet`, `ccmni`),
which nobody on the hotspot can reach even though it starts with 10.

### 2. On the other: Join a device

Open **You → Your devices**, tap **Join a device**, type the code and tap
**Find it**.

### 3. The digits, and the warning

Both screens show six digits and the warning. Compare the digits character for
character, then tap **They match** on **both** devices. If they differ, tap
**They do not** on either: nothing is paired.

### 4. Catch up, by tap

The device that joined catches up once, right after its *They match*. It says
what crossed - *"Sent 3 and took 5. Both are up to date."* - or *"Already up
to date."*

The device that showed its code says *"Paired with the phone. Tap They match
there, or Catch up if you already have."* (or *the tablet*). That is true
whichever of you tapped first.

If the device that joined says *"Waiting for the phone to tap They match. Then
tap Catch up here."* (or *the tablet*), it tapped first and the other screen
had not confirmed yet. Tap **They match** there, then **Catch up** here.

If it says *"There is more to bring across. Tap Catch up again."*, tap again:
one tap carries at most 25 pages of 500.

After that, **nothing moves without a tap** (the owner's rule of 4 Oct 2026:
notify, then tap to sync). Open **Your devices** on the device that joined and
tap **Catch up** beside the other: one tap brings both up to date. The device
that showed its code offers **Type its code** instead, until its code for the
other device has been typed there once. The other device has to have Saekhi
open, on the same network.

## What to check

- On the phone, **Library** holds what you saved in the browser, and **Today**
  names anything you asked to come back to.
- In the browser, the inbox holds what the phone saved, and a reminder set on the
  phone now rings on the laptop. Reminders are re-armed from the log after every
  exchange.
- Between two phones, each has the other's notes, tasks and kept things.
- **Switches did not cross.** Screen time, the clipboard, messages, replies for
  you, Study mode, drift notices and AI-app connectors stay on the device where
  they were turned on (ADR-0190 §5). A switch on in one phone's Settings is
  still off on the other until you turn it on there. Learning settings - how
  Saekhi observes and adapts, asking your own AI, what the party sees - do
  carry over.
- Doing it twice in a row carries nothing the second time. That is the cursors
  working, not a failure.

## When it does not work

**"Could not reach the phone."** (between two apps) or **"Could not reach
it."** (in the browser). Nothing answered: the other device is not open, the
two are on different networks, or its code has changed. Open Saekhi on it and
try again; nothing is lost by a failed attempt, because no cursor moves until
an answer is taken. Between two apps this is the only failure that offers
**Type its new code**: a refusal or an older build answered from the address
this device already has, so a new code would not help.

**The code changed.** Networks hand out new addresses, and the code is only an
address. **The pairing does not change**: it is the pinned key. On the device
that showed the code, tap **Show my code** for the new one. Between two apps,
tap **Type its new code** beside the device, which appears once a catch-up
could not reach it: it re-addresses the device and pairs nothing again. **The
browser has no such button yet**: press *Forget this phone*, then pair with
the new code and compare the digits again. Nothing is lost - the browser asks
for everything again, and the merge skips what each side already holds.

**"Nothing was paired: a device asked again as you tapped. Check the digits
once more."** On the device showing the code, another device said hello in
the moment between the digits appearing and your tap. Nothing was pinned.
Compare the digits on screen now before you tap again; if a device you do not
know is asking, tap **They do not**.

**"does not know this device any more"** (between two apps): the other device
forgot this one. Forget it here and pair the two again. In the browser the
same refusal reads *"The phone does not have this browser paired. If you have
not tapped They match on it, do that there. If it forgot this browser, tap
Forget this phone here and pair again."* The browser cannot tell which of the
two happened, so it says both.

**"is not showing its code."** The device you typed the code of has hidden it.
Open **Your devices** there, tap **Show my code**, and try again.

**"has an older Saekhi" / "has a newer Saekhi."** The two builds differ.
Nothing is lost, and only the device that tapped **Catch up** says anything:

- If the older device tapped, the newer one takes its changes, and the older
  one says *"The other device has a newer Saekhi. Update Saekhi on this device
  to get its changes."*
- If the newer device tapped, it takes the older one's changes and says *"The
  other device has an older Saekhi. Update Saekhi there to give it this
  device's changes."* The older one only answered, and shows nothing.
- A phone too old for link v2 has no `/link/v2` and answers 404. The browser
  says *"Update Saekhi on the phone."* An app says *"The phone has an older
  Saekhi. Update Saekhi there, then try again."* The other way round, a v2
  device answers an old v1 call with a refusal by name (426).

Update the older one and tap **Catch up** again.

**"did not open."** What came back was changed on the way, was an old answer
replayed, or is from a device this one is not paired with. Nothing was taken.
Try again; if it keeps happening, you are on a network you should not trust.

~~**Chrome may not allow it.**~~ **It does** — measured 20 Sep 2026 on Chrome
153 by `extension/test/pairing.cjs`, which stands a phone up on this machine's
own private LAN address (not loopback, which Chrome treats differently) and
drives a real extension through the whole thing: `fetch` to a private address
accepted, both sides computing the same six digits independently, the sealed
exchange completing, and the phone's capture arriving in the browser's inbox.
Nine checks then; eleven on link v2, run again on 5 Dec 2026. It runs in CI.
**The phone in it is a stand-in**: a Node server over the WASM core that
answers the three v2 paths, not the app's own listener.

That was the last part of the browser's design nothing could prove. **What is
still not proved is two different machines**, which is the next paragraph and
is not about Chrome at all, and the app's own listener answering a real
browser.

**Campus, office and hotel Wi-Fi often isolate clients** from each other. Then
nothing on that network can reach the other device, whatever the code says. A
phone hotspot that the other joins works, and so does any home network.

**Not yet known on real phones:** whether a Wi-Fi Android has marked "no
internet" still carries the exchange; how each phone maker names its hotspot
interface; and Android 17's local-network permission, which this app does not
yet ask for (see `docs/known-traps.md`).

**Starting over.** *Forget this phone* (or *tablet*) in the browser, or tap
**Forget it** beside a device in **Your devices**. A catch-up already running
stops before its next page. The ops that already crossed stay where they are;
only the key and the address go.

## What this does not do

- It does not reach across networks. That is what the phone's own server sync is
  for.
- It does not run while the other device is in your pocket. See above, and
  ADR-0069.
- It does not send files yet. The link carries ops, not files.
- It does not send anything to anybody else. Your own devices, one reader, one
  record.

## Related

- `docs/adr/0190-any-saekhi-may-call-any-saekhi.md`
- `docs/adr/0069-the-phone-is-the-hub-and-the-browser-calls-it-by-code.md`
- `docs/runbooks/build-and-load-the-extension.md`
- `docs/runbooks/run-on-android.md`
