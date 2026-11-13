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
| Play's platform floor | **Met** (re-checked 13 Nov 2026): target SDK 36; every native library in the APK - the core, Flutter's, ML Kit's - 16 KB-aligned and the zip aligned, checked after every build by `tools/check-16kb.cjs`; exact alarms only through `SCHEDULE_EXACT_ALARM`, which the reader grants, with a ten-minute window when refused (never `USE_EXACT_ALARM`); application id `com.saekhi.app` (ADR-0119) |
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

**The application id is permanent on Play.** Since 12 Nov 2026 it is
`com.saekhi.app` (ADR-0119), the reverse of saekhi.com. Once one build is
uploaded, that id is the app forever; a different id is a different app with
no users. **It can still be changed until the first upload** - one line,
`applicationId` in `build.gradle.kts`, and `targetPackage` in
`res/xml/shortcuts.xml`. `namespace` stays `com.constellation.constellation`:
it is where the Kotlin lives and nobody outside sees it, so a component is
named `com.saekhi.app/com.constellation.constellation.MainActivity`.

An APK built before 12 Nov carries the old id, so the new one installs
**beside** it as a second app with nothing in it. Move what you have with
*Settings > Backup* (save in the old app, restore in the new), then remove
the old one.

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
4. **Upload an app bundle**, not an APK: `node tools/build-apk.cjs --bundle`.
   It passes the content, Horizon, connector and party addresses (a bare
   `flutter build appbundle` drops them, and the store build would carry one
   roadmap of 83 and no *Report this answer*), refuses a stale core, and says
   where the `.aab` landed. The store splits it per device.
5. **Closed testing first.** Play requires a period of closed testing with real
   testers before a personal developer account can go to production. Recruit
   them before you are ready, not after — this is the step that adds weeks.

---

### The Play forms, from the code (13 Nov 2026)

**Data safety.** Play counts data as *collected* when it leaves the phone,
whether our code or an SDK sends it. Everything our code sends is optional -
nothing leaves without the reader turning the feature on - and all of it is
encrypted in transit.

| What | Leaves for | When | Form |
|---|---|---|---|
| Who studies with whom, a party code, sealed boxes the host cannot open | The party host (ADR-0096) | Only after the reader joins a party | *User IDs*; *Other user-generated content* (end-to-end encrypted). Deletable in the app: *Delete your account* |
| What the reader studied, their notes, and their day - three separate grants - as copies the host cannot read | The connector host (ADR-0089, ADR-0175), read by the AI app the reader chose | Only with `ConnectorAllowed`, per connector | *Other user-generated content*; *App activity*; *Calendar* is **not** ticked (busy times go in as "Busy", never an event) |
| The text the reader asks about | The AI provider the reader chose, with **their own key**, or Saekhi Horizon's relay (ADR-0147), which passes it on and keeps nothing | Only on a tap that asks | *Other user-generated content*; shared with a third party (the AI provider) at the user's request |
| A reported AI answer and the reason | Horizon's relay, kept 90 days, without the install id | Only on *Report this answer* | *Other user-generated content* |
| A random install id (`hz_...`) | Horizon's relay, which counts answers per id per day | With each Horizon answer | *Device or other IDs* (for fraud prevention: the daily ceiling) |
| Device model, app version, ML Kit performance and an ML Kit install id | Google, sent **by the ML Kit SDK**, never the picture or its words | Whenever text is read in a picture | *Device or other IDs*; *App info and performance* (diagnostics) - collected, not shared, processed by an SDK |

**Fetched, not collected** - requests the phone makes that carry nothing of the
reader's but an IP address and the file asked for, each said in the privacy
policy: the study material from the content host; a page the reader shared or
kept, fetched once from its own site (ADR-0115: the reader asked for that
page, as a browser would - Play's *Web browsing* row is for an app that sends
browsing history to its developer, and this sends it nowhere); the speech model
from huggingface.co, once.

**Read on the phone and never sent** - no Data safety row, but each is said in
the app before it is used: the microphone (transcribed on the phone), a shared
screenshot and a kept screen (read by ML Kit on the phone, the image deleted),
the clipboard (only while the app is open), sleep, steps and workouts from
Health Connect, today's screen time and its top apps, the calendar's busy
times, found dates, and captures from the reader's own paired browser on the
same Wi-Fi (ADR-0069). *Add to calendar* reads nothing.

**Permissions that ask for a declaration**:

| Permission | Where in the Console | What to say |
|---|---|---|
| `FOREGROUND_SERVICE_MICROPHONE` (`Listening`) | App content → Foreground service permissions, with a short video | Recording a room the reader started with *Start recording*; it stops when they stop it, and the notification says so |
| `FOREGROUND_SERVICE_MEDIA_PROJECTION` (`ScreenKeeper`, ADR-0112) | Same | One frame of the screen, after Android's own prompt, then it stops; the image is read on the phone and deleted |
| `health.READ_SLEEP`, `READ_STEPS`, `READ_EXERCISE` | App content → Health apps declaration | To plan the day: the night the reader had (ADR-0073), how much they moved (ADR-0141), and workouts that count toward their exercise plan (ADR-0174). Each behind its own switch, read when the day is planned, never stored or sent. **If Play declines one**, remove it from the manifest for the store build and turn its switch off; nothing else depends on it |
| `PACKAGE_USAGE_STATS` | Play asks at review; no form was found on Play's sensitive-permissions page - check the Console | Today's screen time and its top apps, behind *Screen time* (`SignalAllowed`), granted by the reader in Android's Usage access; read on the phone, never kept |
| `SCHEDULE_EXACT_ALARM` (not `USE_EXACT_ALARM`) | None: the reader grants it in *Alarms & reminders*; refused, a ten-minute window is used | - |
| The assistant role (`VoiceInteractionService`, ADR-0114) | Mentioned in the listing and the policy | When the reader makes Saekhi the phone's assistant, a long press of the power button reads the screen to the review; other apps' dictation passes through and nothing is kept. No accessibility service is used |

**Generative AI** (Play's AI-generated content policy): *Report this answer*
sits under every AI answer when the build names a Horizon relay (M06,
ADR-0147). A build with no relay and only own-key AI has no report button:
**do not upload one** - build with `node tools/build-apk.cjs --bundle`, which
always names the relay.

**App content declarations** (each is a short form; answer from this):
Ads - **no**. In-app purchases - **none**. Financial features - **none**.
Government app - **no**. News app - **no**. Health apps - **the declaration
is required**, because the app reads Health Connect: tick only what it does
(activity and fitness, sleep), and say it is not a medical device and gives no
medical advice. Data safety - the table above. Target audience - **the owner's answer** (`q-under-18`):
if under-18s are admitted, Play's Families and teen rules apply.

**Account deletion**: in the app, the party sheet's *Delete your account*;
on the web, the page drafted in `docs/store/delete-account.md`, which must be
published at a URL given to Play. It covers the party host, the connector
host's copies (turning each connector off removes it) and Horizon's reports
(90 days).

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
