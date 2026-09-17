# Pair the phone and the browser

**When:** the first time you want what you save in the browser to reach the
phone, and again on any network where the phone gets a new address.
**Time:** about two minutes, once both are built and installed.
**You need:** the app running on the phone, the extension loaded in Chrome, and
both on the same Wi-Fi.

The phone listens and the browser calls it (ADR-0069). Nothing goes through a
server, and nothing crosses until a person has compared six digits on the two
screens.

## Steps

### 1. On the phone: show the code

Open **You → Your browser**. It shows an eight-character code and the address it
points at.

Leave the sheet open. **The phone answers a pairing request only while it is
open** — and only while the app is in front of you at all, because Android stops
background servers and iOS will not accept connections for an app you are not
looking at.

If it says the phone is not on a local network, join the Wi-Fi the computer is
on. Mobile data has no address a browser on your desk can reach.

### 2. In the browser: type it

Open the extension, then **Tune this → Your phone**. Type the code and press
**Pair**.

The code is an address, not a secret: it carries the phone's IPv4 address and
which of the eight ports from 47310 it bound, plus a check that catches almost
every typo. A mistyped code says so rather than failing to connect.

### 3. Compare the six digits

Both screens now show six digits. **They have to be the same, character for
character.**

- Same on both: press **They match** in the browser and **They match** on the
  phone. Each side pins the other's key, and that is the pairing.
- Different: press **They do not**. Nothing is pinned. Two different numbers mean
  something else answered, and the thing to do is try again on a network you
  trust.

### 4. Send and receive

Press **Send and receive now** in the browser. It says what crossed — "sent 12
entries, took 3". After that the browser tries the phone every fifteen minutes
and after every save, and fails quietly whenever the phone is not open.

## What to check

- On the phone, **Library** holds what you saved in the browser, and **Today**
  names anything you asked to come back to.
- In the browser, the inbox holds what the phone saved, and a reminder set on the
  phone now rings on the laptop. Reminders are re-armed from the log after every
  exchange.
- Doing it twice in a row carries nothing the second time. That is the cursors
  working, not a failure.

## When it does not work

**"Could not reach it."** The phone is not open, or the two are on different
networks. Open the app on the phone and press the button again; nothing is lost
by a failed attempt, because neither cursor moves until the phone answers.

**Chrome may not allow it.** Chrome's Local Network Access work gates requests
from *web pages* to private addresses, and it is not documented what it does for
an extension holding host permissions. If the exchange fails with a network
error while the phone is plainly open and reachable, that is the likely cause:
check the extension's service-worker console (`chrome://extensions` → the
extension → **service worker**) for a blocked request, and accept the prompt if
Chrome shows one. This is the one part of the design that could not be proved in
a test — see `known-traps.md`.

**Campus, office and hotel Wi-Fi often isolate clients** from each other. Then
nothing on that network can reach the phone, whatever the code says. A phone
hotspot that the laptop joins works, and so does any home network.

**The phone's address changed.** Networks hand out new ones. Open **Your
browser** on the phone for the new code, and type it in the browser again — the
pairing survives, because the pairing is the key, not the address.

**Starting over.** *Forget this phone* in the browser, or tap a browser in the
phone's list to forget it. The ops that already crossed stay where they are; only
the key and the address go.

## What this does not do

- It does not reach across networks. That is what the phone's own server sync is
  for.
- It does not run while the phone is in your pocket. See above, and ADR-0069.
- It does not send anything to anybody else. Two devices, one reader, one log.

## Related

- `docs/adr/0069-the-phone-is-the-hub-and-the-browser-calls-it-by-code.md`
- `docs/runbooks/build-and-load-the-extension.md`
- `docs/runbooks/run-on-android.md`
