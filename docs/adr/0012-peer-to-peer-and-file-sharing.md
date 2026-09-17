# ADR-0012: Devices on the same network, and sending things to people

**Status:** accepted, not built. **Section 5's row for the browser extension is
  superseded by [ADR-0069](0069-the-phone-is-the-hub-and-the-browser-calls-it-by-code.md)**,
  which makes the phone the listener and the extension the caller. Sections
  2, 3 and 4 stand as written; section 1's unsequenced-outbox exchange was
  already superseded by [ADR-0018](0018-the-archive.md), where an op id is
  its identity and a position is local bookkeeping.
**Date:** 2026-08-29
**Builds on:** [ADR-0001](0001-append-only-op-log.md),
[ADR-0011](0011-the-server-and-what-we-keep.md)

## Context

Two devices on the same wifi should not need a round trip through a datacentre
to agree about what you learned this morning. And a saved paper should be
sendable to the person next to you without either of you uploading it.

Both were asked for together, and they are not the same feature. Pulling them
apart is most of this document.

## Decision

### 1. Peers trade outboxes. They never trade sequence numbers.

`sync.rs` is explicit: **the server assigns sequence numbers, always.** That one
rule is what removes the entire class of sync conflicts — two devices offline at
once cannot both claim #413, so there is nothing to merge.

Peer-to-peer therefore cannot be the same protocol minus the server. It is a
weaker exchange:

- A device offers its **unsequenced `PendingOp`s**.
- The receiver applies them locally and adds them to *its* outbox.
- Whichever device reaches a server first gets them sequenced. The other pushes
  the same `OpId`s and is told `duplicates`.

`OpId` dedup was designed in from ADR-0001, and `PushResult` already counts
duplicates as a normal outcome rather than an error, so the plumbing exists.

**The cost, stated plainly:** ops learned over a LAN carry no `Seq` until
somebody syncs, so they cannot be pulled by cursor and a third device will not
see them until then. They are fully real to local projections immediately. This
is the honest trade, and it is small.

An alternative — electing a local authority that assigns sequence numbers —
was rejected outright. It forks the one number the whole architecture depends
on being unambiguous.

### 2. Blob transfer needs no trust at all

Because a blob is named by the SHA-256 of its own bytes (ADR-0011 §2), a
recipient verifies what arrives against what the op already claimed. A malicious
peer can waste your bandwidth and nothing else.

So the two halves have completely different security requirements:

| | Needs |
|---|---|
| Op exchange | an authenticated, paired peer |
| Blob transfer | nothing. Hash it. |

That asymmetry is what makes the aggressive version safe: any device on the
network — including a stranger's — may serve you bytes.

### 3. Pairing, for ops only

X25519 on first contact, both screens show six digits derived from the shared
secret, the human confirms they match, the peer's key is pinned. Ops are
accepted only from pinned peers.

This is not ceremony. Accepting ops from an unpaired peer is an **injection into
your knowledge log** — someone could add cards, assert graph edges, or mark
concepts mastered, and every one of those would look exactly like your own work
forever after.

### 4. Sending to another person is a different feature, with a gate

Sharing with your own devices is a sync problem. Sharing with someone else is a
consent problem, and the difference is a screen:

- Received things land in an **inbox that is not your log**. Nothing enters your
  op log until you accept it.
- Accepting rewrites the ops under **your own `OpId`s**. Their review history is
  not yours; a card someone sends you starts unlearned. Anything else would
  corrupt your scheduler with someone else's memory.
- The blob comes across verified by hash, so the bytes need no trust even though
  the sender does.

### 5. Which surfaces can play

| Surface | Discovery | Role |
|---|---|---|
| Flutter mobile / desktop | mDNS `_constellation._tcp` | full peer |
| Browser extension | cannot do mDNS, cannot listen on a socket | server only, or native messaging to the desktop app on the same machine |

Platform costs that will each take a day: iOS needs
`NSLocalNetworkUsageDescription` plus declared Bonjour services and shows a
permission prompt; Android 13+ needs `NEARBY_WIFI_DEVICES`; and a great many
corporate, campus and hotel networks block multicast entirely — so **a manual
"connect by code" path is not a fallback, it is a requirement**. Campus wifi is
where the audience is.

## Alternatives

**Blobs over LAN, ops through the server.** Much simpler — no pairing at all,
since blobs are trustless. Rejected because offline sync between your own
devices is most of the appeal, and a study session on a train is a real case.

**A full CRDT so peers can sequence independently.** This is the standard answer
and it is the wrong one here. The append-only log with server-assigned sequence
is *already* the simplification that bought us no merge logic; replacing it with
a CRDT to support an offline case would pay for peer sync with complexity in
every projection, forever.

**WebRTC so the extension can peer too.** Needs a signalling server, which means
it is not really peer-to-peer, and the extension is the one surface that always
has the server available anyway.

## Consequences

- The extension is a second-class citizen on a LAN, permanently. That is
  acceptable: it is the surface most likely to be online.
- A "connect by code" path must exist from day one, not as a fallback.
- Person-to-person sharing needs a receive inbox — a screen that does not exist
  in the design book yet, and the first place the product has to talk about
  other people at all.
- `Session::absorb` already replays typed ops, so the local half of accepting a
  peer's outbox is a call that exists.

## Revisit when

- Anyone proposes letting a peer assign a sequence number. The answer is no, and
  §1 is why.
- Sharing becomes many-to-one (a teacher pushing a deck to a class). That is a
  publishing problem, not a peer-to-peer one, and it belongs on the server.
