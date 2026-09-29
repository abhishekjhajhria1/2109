# Ship it

**When:** you want the app in somebody's hands, and eventually on a store.

**Who:** the first half is a person, not an agent. Accounts, payment cards,
legal identity and a signing key cannot be delegated, and one of them is
irreversible. Read that section before doing anything.

**Time:** an hour for a sideloaded APK you can send to anyone. A day spread over
two weeks for the Play Store, most of it waiting.

---

## Stage 0 — What already exists, so you do not rebuild it

| | Status |
|---|---|
| The core, all three boundaries | Built, 722 tests |
| The Android app | Built, runs on a device against the real core |
| **The server** | **Built** — `crates/server`, 2,877 lines, 53 tests: accounts (Argon2id, opaque session tokens), sync (`GET`/`POST /v1/ops`), content delivery with ETag, blobs, tiers |
| The content | 1,005 concepts, 2,557 cards, 72 roadmaps across 16 bundles (29 Sep 2026) |
| A client that talks to the server | **Nothing. Zero HTTP requests have ever been made** |
| A host for the server | Nothing |
| TLS, rate limiting, password reset | Nothing — the startup banner says so |
| A signing key | Nothing. Release builds are signed with the **debug** key |
| LICENSE, privacy policy | Nothing |

**The server is not the missing piece.** A client call and a host are.

---

## Stage 1 — The APK you can send to a person today

This works now and needs no account anywhere.

```bash
cd app
flutter build apk --split-per-abi --release
```

Send `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (28.9 MB). The
recipient enables "install unknown apps" for whatever they open it from.

**What is true of this build, and must be said when you send it:** it is signed
with the debug key. It installs, it runs, it is not private to you, and it
**cannot be upgraded into a Play-signed build later** — the key differs, so the
store version installs as a separate app. Fine for testing. Not fine for anybody
who will put real study history into it.

---

## Stage 2 — The signing key. Do this before the first real user

**This is the irreversible one.** An Android update must be signed with the same
key as the version before it. Lose the key and you cannot update your own app —
you can only publish a different one under a new name and abandon everybody on
the old one.

1. **Create it once**, and never again:

   ```bash
   keytool -genkey -v -keystore constellation-upload.jks \
     -keyalg RSA -keysize 4096 -validity 10000 -alias upload
   ```

   Validity is deliberately ~27 years. A key that expires mid-life is the same
   problem as a lost one.

2. **Back it up in two places that are not this machine**, along with the
   passwords. A password manager and an encrypted archive somewhere else.

3. **Point Gradle at it without committing it.** `app/android/key.properties`
   holds the passwords and `build.gradle.kts` reads them, replacing the
   `signingConfig` TODO in the `release` block. `.gitignore` covers
   `*.jks`, `*.keystore` and `key.properties` — check that it still does before
   your first commit after creating the key, because a keystore in a repository
   is a keystore anybody who clones it can publish with.

4. **Turn on Play App Signing** when you first upload. Google keeps the
   distribution key; yours becomes an upload key that can be reset if lost. It
   is the single biggest reduction in "one lost file ends the project" risk, and
   it is only offered at first upload.

---

## Stage 3 — Play Store

Only a person can do 1, 2 and 5.

1. **Developer account** — one-off fee, and identity verification that can take
   days. Start it before you need it.
2. **A privacy policy at a public URL.** Required, and the listing is rejected
   without it. This app makes it easier than most: nothing leaves the device
   yet. Say what the share target does with a screenshot (reads it on-device,
   writes nothing until you save), and that there is no analytics and no
   account.
3. **Data safety form.** Answer it from the code, not from memory. Today the
   honest answer is that no data is collected or shared. **That answer stops
   being true the day sync ships**, and the form must be updated in the same
   release.
4. **Upload an app bundle**, not an APK: `flutter build appbundle --release`.
   The store splits it per device, so nobody downloads three architectures.
5. **Closed testing first.** Play requires a period of closed testing with real
   testers before a personal developer account can go to production. Recruit
   them before you are ready, not after — this is the step that adds weeks.

---

## Stage 4 — The server, when sync matters

Nothing here is blocked on a decision; it is a day of work and a host.

1. **The client half.** No client has ever made an HTTP request. The protocol,
   the routes and the op cursor all exist (`brain_ops_since`, `brain_merge`,
   `crates/core/src/sync.rs`); what is missing is the code that calls them.
   **Content delivery is the right first call** — `GET /v1/content` with an
   ETag, no account needed — because it means a wrong prerequisite can be fixed
   in a day instead of an app store review, on the part of the product most
   likely to be wrong.
2. **A host.** The smallest box any provider sells is enough: it is one process
   writing append-only files. Give it a disk that gets backed up.
3. **TLS terminates in front**, in the reverse proxy. The server speaks plain
   HTTP by design and says so at startup.
4. **Rate limiting in front too.** `/v1/login` currently answers as fast as
   anybody can ask.
5. **Before real accounts:** there is no password reset, no email verification,
   no session expiry and no logout. A forgotten password is a lost account
   today. That is acceptable for people you know and not for strangers.

---

## Stage 5 — Two decisions that are not technical

- **A LICENSE.** The syllabus DAG is the stated moat. Without a licence file the
  default is "all rights reserved", which is a decision made by omission rather
  than on purpose.
- **What the free tier is.** The metering exists (`projection::meter`) and the
  tier mechanism exists server-side. Nothing decides where the line is.

---

## Verify

- The APK installs on a phone that has never had it, and the first screen is the
  exam picker rather than a crash.
- Pick a roadmap, answer a card, force-stop, reopen: the census moved and stayed
  moved.
- `adb shell run-as … cat files/ops.jsonl` on a debug build shows the ops. On a
  release build it will not, which is correct.

## If it goes wrong

- **"App not installed" on a phone that already has it.** A different signing
  key. Uninstall first; this is exactly the problem Stage 2 exists to prevent
  happening after real use.
- **`INSTALL_FAILED_NO_MATCHING_ABIS`.** Wrong architecture — see
  [`build-for-mobile.md`](build-for-mobile.md).
- **Play rejects the listing for the data safety form.** Almost always the share
  target: it reads images, and the form must say so even though the image never
  leaves the phone.
