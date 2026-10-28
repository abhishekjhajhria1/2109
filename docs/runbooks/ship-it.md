# Ship it

**When:** you want the app in somebody's hands, and eventually on a store.

**Who:** the first half is a person, not an agent. Accounts, payment cards,
legal identity and a signing key cannot be delegated, and one of them is
irreversible. Read that section before doing anything.

**Time:** an hour for a sideloaded APK you can send to anyone. A day spread over
two weeks for the Play Store, most of it waiting.

---

## Stage 0 — What already exists, so you do not rebuild it

**Re-checked 18 Oct 2026** (the table below said 722 tests and 72 roadmaps
until then):

| | Status |
|---|---|
| The core, all three boundaries | Built, 1,104 Rust tests |
| The Android app | Built; the release build compiles and passes R8 and release lint (18 Oct 2026) |
| Play's platform floor | **Met**: target SDK 36, both `libbrain.so` 16 KB-aligned (`0x4000`), no exact-alarm permission (`setWindow`) |
| Backup | **Decided** (ADR-0113): the log travels, secrets do not - `res/xml/backup_rules.xml` |
| **The server** | **Built** — `crates/server`: accounts (Argon2id, opaque session tokens), sync (`GET`/`POST /v1/ops`), content delivery with ETag, blobs, tiers |
| The content | 2,045 concepts, 4,665 cards, 83 roadmaps across 27 bundles, served per path by the `11x` Worker |
| A client that talks to the server | The content fetch, the party host (ADR-0096) and the connector host (ADR-0089). **Not** sync |
| TLS, rate limiting, password reset | Nothing on `crates/server` — the startup banner says so |
| A signing key | **Gradle is ready for one** (stage 2); until it exists, release builds are signed with the **debug** key |
| LICENSE, privacy policy | No LICENSE. A privacy policy **draft** in `docs/store/privacy-policy.md`, for the owner to read and publish |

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

3. **Point Gradle at it without committing it.** Since 18 Oct 2026
   `build.gradle.kts` reads `app/android/key.properties` when it exists, and
   signs release builds with it; without it they are signed with the debug
   key as before. The file holds four lines:

   ```properties
   storeFile=../../../constellation-upload.jks   # relative to app/android
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```

   `.gitignore` covers `*.jks`, `*.keystore` and `key.properties` — check that
   it still does before your first commit after creating the key, because a
   keystore in a repository is a keystore anybody who clones it can publish
   with. Check the result with `apksigner verify --print-certs` on the built
   APK: `CN=Android Debug` means the key was not found.

4. **Turn on Play App Signing** when you first upload. Google keeps the
   distribution key; yours becomes an upload key that can be reset if lost. It
   is the single biggest reduction in "one lost file ends the project" risk, and
   it is only offered at first upload.

---

## Stage 2½ — One name that cannot change

**The application id is permanent on Play.** It is still the template's
`com.constellation.constellation` (`build.gradle.kts`, under a TODO), from
before the product had a name. Once one build is uploaded, that id is the app
forever; a different id is a different app with no users. Decide it - keep it,
or something like `com.saekhi.app` once `saekhi.com` is bought (ADR-0144) -
**before the first upload**, and
change `applicationId` and `namespace` together.

---

## Stage 3 — Play Store

Only a person can do 1, 2 and 5.

1. **Developer account** — one-off fee, and identity verification that can take
   days. Start it before you need it.
2. **A privacy policy at a public URL.** Required, and the listing is rejected
   without it. **A draft is in `docs/store/privacy-policy.md`**, written from
   the code on 18 Oct 2026 - read it, change what is not true of your build,
   and publish it on the site. The account deletion page Play also asks for is
   drafted beside it (`docs/store/delete-account.md`).
3. **Data safety form.** Answer it from the code, not from memory. **"No data
   is collected" stopped being true** with the party host and the connectors;
   the answers as of 18 Oct 2026 are in *The Play forms, from the code*,
   below, and the form must change in the same release as anything that sends
   something new.
4. **Upload an app bundle**, not an APK: `flutter build appbundle --release`.
   The store splits it per device, so nobody downloads three architectures.
5. **Closed testing first.** Play requires a period of closed testing with real
   testers before a personal developer account can go to production. Recruit
   them before you are ready, not after — this is the step that adds weeks.

---

### The Play forms, from the code (18 Oct 2026)

**Data safety.** Play counts data as *collected* when the app sends it off the
phone. Everything below is optional - nothing leaves without the reader
turning the feature on - and encrypted in transit.

| What | Leaves for | When | Form |
|---|---|---|---|
| Who studies with whom, a party code, sealed boxes the host cannot open | The party host (ADR-0096) | Only after the reader joins a party | *User IDs*; *Other user-generated content* (end-to-end encrypted). Deletable in the app: *Delete your account* |
| What the reader studied, and separately their notes, as a copy the host cannot read | The connector host (ADR-0089), read by the AI app the reader chose | Only with `ConnectorAllowed`, per connector | *Other user-generated content*; *App activity* |
| The text the reader asks about | The AI provider the reader chose, with **their own key** | Only on a tap that asks | *Other user-generated content*, sent to a third party at the user's request |
| Nothing else | - | - | - |

**Read on the phone and never sent** - no Data safety row, but each is said in
the app before it is used: the microphone (transcribed on the phone), a shared
screenshot and a kept screen (read by ML Kit on the phone, the image deleted),
the clipboard (only while the app is open), sleep from Health Connect, today's
screen-time total, and found dates. *Add to calendar* reads nothing.

**Foreground service declarations** (Play Console → App content → Foreground
service permissions), each with a short video:

- `microphone` (`Listening`): recording a room the reader started with *Start
  recording*; it stops when they stop it, and the notification says so.
- `mediaProjection` (`ScreenKeeper`, ADR-0112): one frame of the screen, after
  Android's own prompt, then it stops; the image is read on the phone and
  deleted.

**Health Connect** (Play Console → Health apps declaration): `READ_SLEEP` only,
to plan the day around the night the reader had (ADR-0073); read when the day
is planned, never stored.

**Generative AI** (Play's AI-generated content policy): an app that shows AI
text must let the reader report it **without leaving the app**. **Nothing does
this yet** - it is designed into the *Ask your second brain* work and is a
blocker before the first upload.

**Account deletion**: in the app, the party sheet's *Delete your account*;
on the web, the page drafted in `docs/store/delete-account.md`, which must be
published at a URL given to Play.

**Closed testing**: a new personal developer account needs a closed test with
at least 12 testers for 14 days before production. Recruit them first.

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
