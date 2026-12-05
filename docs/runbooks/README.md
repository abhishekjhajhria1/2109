# Runbooks

Task recipes. If a task is done more than twice, it gets a runbook.

A runbook is not documentation of how the system works - that is
`../architecture.md`. A runbook is **the exact steps to accomplish one thing**,
written so someone who has never done it can follow it without understanding the
whole system.

## Format

```
# <Task>
**When:** the situation that brings you here.
**Time:** rough.
**You need:** access, tools, prerequisites.

## Steps
1. ...

## Verify
How you know it worked.

## If it goes wrong
The two or three common failures and their fixes.
```

## Planned

| Runbook | Purpose | Status |
|---|---|---|
| [`add-a-feature.md`](add-a-feature.md) | The one to read before adding anything | **Written** |
| [`build-and-load-the-extension.md`](build-and-load-the-extension.md) | Build the WASM and load the extension in Chrome | **Written** |
| [`build-and-test.md`](build-and-test.md) | Build and test the Rust core, and check the extension wiring | **Written** |
| [`run-on-android.md`](run-on-android.md) | Run the app on an emulator - the only harness that catches a dead tap | **Written** |
| [`build-for-mobile.md`](build-for-mobile.md) | Build `libbrain.so` for the three Android ABIs, and build an APK small enough to send somebody | **Written** |
| [`see-a-state-that-takes-days.md`](see-a-state-that-takes-days.md) | Seed a real op log, for screens that only appear after a history and therefore cannot be reached by tapping | **Written** |
| [`update-the-roadmaps.md`](update-the-roadmaps.md) | Add or change a roadmap so the Atlas grows as expected and two roadmaps that care about the same things are joined: the keys, the pattern, `tools/links.cjs`, and the loop to Cloudflare | **Written** |
| [`publish-the-content.md`](publish-the-content.md) | Stand the content host up on Cloudflare Pages, then correct or add a roadmap without an app update | **Written** |
| [`free-stack.md`](free-stack.md) | Serve real people for nothing: the free tier that carries the syllabus, one command that proves it, and what the free path deliberately leaves out | **Written** — the Supabase half is out of date since ADR-0082; see `publish-the-content.md` |
| [`ship-it.md`](ship-it.md) | Get the app into somebody's hands, and eventually onto a store — including the one irreversible step | **Written** |
| [`switch-on-the-servers.md`](switch-on-the-servers.md) | Put Horizon, the connector host and the party host on Cloudflare from GitHub with one token, add the two keys, set Brevo up for saekhi.com, and test all three | **Written** (ADR-0148) — the owner runs it once; not yet run on the account |
| [`study-with-someone.md`](study-with-someone.md) | Stand the party host up on Cloudflare with a free Brevo key, build the app with it, and check two phones meet | **Written** — from a computer; `switch-on-the-servers.md` is the easier way |
| [`pair-the-phone-and-the-browser.md`](pair-the-phone-and-the-browser.md) | Pair the phone and the extension, or two of your own phones (or a phone and a tablet), on one network or a hotspot: show a code, compare six digits, and trade ops with no server between them; two apps catch up by tap (ADR-0190) | **Written**; the two-phone half never run on real phones |
| `add-a-capture-source.md` | Support a new site or content type in the extension | TODO |
| `add-a-syllabus.md` | Add a new exam overlay onto the Concept DAG | TODO |
| `add-a-concept.md` | Add or correct a Concept and its edges | TODO |
| `rebuild-projections.md` | Repair a corrupt index by replaying the op log | TODO |
| `debug-sync.md` | Diagnose a client that is out of date or diverged | TODO |
| `add-an-op-type.md` | Extend the op schema (requires an ADR) | TODO |
| `release-extension.md` | Ship to Chrome/Firefox stores | TODO |
| `run-batch-generation.md` | Generate flashcards or explanations via the Batch API | TODO |
