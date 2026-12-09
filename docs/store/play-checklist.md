# Putting Saekhi on Play - your steps, in order

> Written 13 Nov 2026 for the owner. Everything the code can do is done:
> the release build is 16 KB-aligned, targets Android 16 (SDK 36), carries the
> id `com.saekhi.app` (ADR-0119), and builds a store bundle with one command.
> **What is left needs you** - an account, a key, a few answers and twelve
> people. The why behind each step is in `docs/runbooks/ship-it.md`.

## This week (each takes calendar time, so start now)

1. **Make the Play developer account** at play.google.com/console - a one-off
   US$25 and an identity check that can take days. Personal or organisation is
   your call (`q-play-account`): a new **personal** account must run a closed
   test with **12 testers for 14 days** before it can publish; an organisation
   account needs a D-U-N-S number but skips that rule.
2. **Find your 12 testers** (`q-first-campus`). They need a Gmail address and
   an Android phone, and must stay opted in for 14 days in a row. Ask 15-20,
   because some drop.
3. **Confirm the id.** `com.saekhi.app` is built in. Once one build is
   uploaded it can never change. If you want another, say so before step 6.

## On your own computer (never in this repository)

4. **Make the upload key** - once, ever:

   ```bash
   keytool -genkey -v -keystore saekhi-upload.jks -keyalg RSA -keysize 4096 -validity 10000 -alias upload
   ```

   Back it up, with its passwords, in two places that are not that computer.
   Then make `app/android/key.properties` (four lines, shown in ship-it.md
   Stage 2). **Never commit either file**; `.gitignore` already refuses them.
5. **Build the bundle**:

   ```bash
   node tools/build-apk.cjs --bundle
   ```

   It refuses a stale core, passes the server addresses, checks every native
   library is 16 KB-aligned, and prints where `app-release.aab` landed.

## In the Play Console

6. **Create the app** - name *Saekhi*, app (not game), free. Upload the
   `.aab` to **Testing → Closed testing**, and say **yes to Play App
   Signing** (Google keeps the real key; yours can be reset if lost).
7. **Publish the two pages** on saekhi.com and give Play their addresses:
   - the privacy policy - `docs/store/privacy-policy.md`, with the blanks
     filled in (your contact email, `q-privacy-contact`; the server
     addresses, `q-hosts-live`; the minimum age);
   - the account deletion page - `docs/store/delete-account.md`.
8. **Answer the forms** from *The Play forms, from the code* in ship-it.md -
   Data safety, the two foreground services (a short screen recording each),
   the Health apps declaration (it reads sleep, steps and workouts from
   Health Connect to plan the day; not a medical app), and the App content
   questions (no ads, no purchases, not a news, government or financial app).
   **Since ADR-0182, two more:**
   - **The SMS permissions declaration** (`SEND_SMS`). Use case: *Assistant*
     - Saekhi sends a text the reader asks for only while it holds the
     phone's assistant role, and stops when it does not. Play reviews this
     and can refuse it; if it does, remove `SEND_SMS` from the manifest and
     the app opens the message in WhatsApp or Messages instead - nothing
     else changes.
   - **Notification access** in Data safety and the prominent disclosure:
     messages read only during a busy stretch the reader's plan names, kept
     on the phone for a day, never shared; a busy reply only to people the
     reader picked. Record a short video of the switch, the Android access
     screen and the *While you were busy* card.
   **Since ADR-0192 (6 Dec 2026):**
   - **Calendar events** in Data safety: when each event starts and ends is
     read on the phone; with *Show meeting names* (its own switch, off until
     turned on) each event's name too, shown only on the phone and never
     kept or sent. Only the busy times a connected *Your day* copy carries
     leave the phone, as Busy with a time and length and never a name.
     Answer the form's calendar row from that.
9. **Target audience.** Are any testers under 18 (`q-under-18`)? If the app
   admits under-18s, Play's teen rules apply, and India's data law asks for a
   parent's consent. Saying *18 and over* for the test is the simple start.
10. **The store listing** - a short description, a full one, a 512 px icon,
    a 1024x500 feature graphic and at least two phone screenshots. The
    `positioning` skill holds the words to use.
11. **Add the testers' emails** to the closed test, send them the opt-in
    link, and start the 14 days.

## Before step 11 (so the testers' first day works)

- **Deploy the servers** (`docs/runbooks/switch-on-the-servers.md`) - or
  build without their addresses, and remove their rows from the policy.
  Without Horizon's relay, a build has no *Report this answer*, and Play
  requires one wherever AI text is shown.
- **Run the release build on your phone** through
  `docs/runbooks/run-on-android.md` → *Before the first Play upload*. Nothing
  in it has run on a real phone yet.

## After the 14 days

Apply for production in the Console. Google asks what the testers found and
what you changed; answer from what they told you.
