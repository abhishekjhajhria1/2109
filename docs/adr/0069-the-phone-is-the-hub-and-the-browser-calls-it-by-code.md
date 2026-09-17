# ADR-0069: The phone is the hub, and the browser calls it by code

- **Status:** Accepted
- **Date:** 2026-09-16
- **Deciders:** the user, choosing that the browser extension shares only with
  the reader's phone on the same network, and that only the phone talks to a
  server
- **Supersedes:** [ADR-0012](0012-peer-to-peer-and-file-sharing.md) §5's row
  for the browser extension ("server only, or native messaging"), and §1 for this
  path: peers here trade committed ops by id, as ADR-0018 already settled
- **Builds on:** [ADR-0012](0012-peer-to-peer-and-file-sharing.md) §3 (pairing
  before any op), [ADR-0067](0067-projections-fold-in-the-order-things-happened.md)
  (merging in both directions converges),
  [ADR-0068](0068-what-is-waiting-on-you-is-one-list-both-devices-compute.md)
  (what the browser does with what arrives)

## Context

ADR-0012 described peers as full equals that discover each other with mDNS, and
gave the browser extension no part: an extension cannot listen on a socket and
cannot resolve mDNS. The reader's own words are the design now - the extension
shares with the phone when both are on one network, and the phone is the only
device that talks to a server.

What the platforms allow, checked rather than assumed:

- **An extension service worker can call a private address.** Chrome's Local
  Network Access work gates *websites* reaching private addresses; how it treats
  an extension holding host permissions is not documented, and has to be tried on
  a real browser before this ships.
- **A phone listens only while the app is open.** Android stops background
  servers and iOS does not accept connections for an app in the background. The
  phone is reachable when the reader has it open - which is also when they are
  looking at it.
- **Local network permission.** Android 17 requires `ACCESS_LOCAL_NETWORK` for
  apps targeting it, for inbound connections too; iOS asks with
  `NSLocalNetworkUsageDescription`.
- **Campus and office Wi-Fi often isolates clients** and blocks multicast. The
  reader this is for is on exactly that network, so a typed code is the path,
  not the fallback ADR-0012 already said it had to be.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **The phone listens; the browser calls it by a typed code; pairing by six digits; every exchange sealed** | Works where multicast is blocked. No server between two of one person's devices. The code carries no secret, so showing it is harmless | One code typed once per network, and again when the phone's address changes |
| mDNS discovery | Nothing to type | An extension cannot do it; blocked on the networks this is for |
| A server relay | Works across networks | The reader chose the opposite. Every capture would leave the room to come back into it |
| Native messaging to a desktop app | A real socket | There is no desktop app, and a phone is not on the same machine |
| Plain HTTP, pairing by a shared code only | Simplest | Anything on the network could read every capture, and a typed code short enough to type is short enough to guess |

## Decision

### 1. Where: an eight-character code

The phone binds the first free port of eight starting at 47310, finds its IPv4
address on the local network, and shows **`XXXX-XXXX`**: the address, which of
the eight ports, and a five-bit check, in Crockford base32. The browser reads it
forgiving case, spaces and the letters people type for digits. A mistyped code is
reported as a typo, not as a phone that will not answer.

The code is an address, not a secret. The phone's address changes when the
network gives it a new one; the browser then asks for the new code and keeps the
pairing, because the pairing is the phone's key, not its address.

### 2. Who: pairing by numeric comparison

Both devices hold a long-lived X25519 key made from their own CSPRNG and never
written to the op log. Pairing is the numeric comparison Bluetooth LE Secure
Connections uses:

1. The browser sends its public key.
2. The phone answers with its public key and a **commitment** to a random nonce.
3. The browser reveals its own nonce.
4. The phone reveals the nonce it committed to; the browser checks it.
5. Both screens show **six digits** derived from both keys and both nonces. The
   reader confirms they match on each device, and each pins the other's key.

Somebody in the middle has to fix both halves before learning the phone's nonce,
so the two screens agree for them one time in a million, and every attempt shows
a person two different numbers. The phone answers pairing requests **only while
its pairing sheet is open**, and refuses any request carrying a web page's
`Origin`, so a site open in the same browser cannot pose as the extension.

### 3. Sealed: pages of ops, one key per direction

After pairing, keys come from X25519 and HKDF-SHA256 over both public keys, one
per direction, and every message is XChaCha20-Poly1305 with a fresh random
24-byte nonce. A request cannot be replayed back to its sender as a reply, a
changed byte refuses the whole message, and a device that is not pinned cannot
open anything.

**Replaying a captured request gains nothing.** Merging is idempotent by op id,
so a replayed request adds nothing, and the reply is sealed to the browser.

### 4. The exchange

The browser calls; the phone answers; each call carries a page each way.

- The browser sends its own ops after the last position the phone took, and the
  position in the phone's log it already has.
- The phone merges them (ADR-0067 folds them in the order things happened),
  writes them through, and replies with its ops after that position - **leaving
  out the ops it has just been sent**, so nothing is echoed back.
- The browser merges the reply, stores what it took, and moves both cursors. It
  calls again while either side said there was more.

Cursors are positions in each device's own log, which only ever grows (I-3), so
"everything after here" is exact and an interrupted exchange resumes where it
stopped. After an exchange the browser re-arms reminders from the log, which is
how a reminder set on the phone rings on the laptop.

### 5. Everything that must be right lives in Rust

`crates/link` is pure - no clock, no randomness, no I/O - and holds the code, the
pairing arithmetic and the sealing. `brain-wire` holds the exchange against a
`Session`. JavaScript and Dart open sockets, store two keys and two cursors, and
draw the screens. Neither decides anything, and both are asked the same questions
of the same code.

## Consequences

**What this makes easy.** Whatever the reader saves in the browser reaches the
phone the next time the phone is open on the same network, and the phone's
reminders, reviews and decisions reach the browser in the same call.

**What it costs.**

- *The phone has to be open.* An exchange attempted while it is closed fails
  quietly and is tried again; nothing is lost, because nothing moves until both
  cursors do.
- *A code to type*, once per network and again when the address changes.
- *IPv4 only.* An IPv6-only network is not carried by an eight-character code.
- *Keys at rest are as safe as the device's app storage.* The phone's key is in
  its private files and the browser's in extension storage. Moving them to the
  Android Keystore and a non-extractable WebCrypto key is later work.
- *Chrome may prompt*, or refuse, once Local Network Access covers extensions.

**What it forecloses.** Two browsers exchanging directly, and a browser reaching a
phone on another network. Both go through the phone and its server, which is the
reader's decision rather than a limit of this design.

## Revisit when

- Chrome documents Local Network Access for extensions, or blocks it.
- Readers are seen retyping codes often. Then the phone shows a QR code, or keeps
  its port and asks the network for a stable address.
- A second browser or a desktop app wants to join. Then the phone relays between
  its peers, and cursors become per-peer on both sides of it - which they already
  are on the phone.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
