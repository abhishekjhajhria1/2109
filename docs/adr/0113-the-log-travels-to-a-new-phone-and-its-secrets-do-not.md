# ADR-0113: The log travels to a new phone, and its secrets do not

- **Status:** Accepted - 18 Oct 2026
- **Date:** 2026-10-18
- **Deciders:** the owner (*"Back up the log"*, 18 Oct 2026, asked whether notes
  and the log should come with them through Android's backup), with Claude
- **Builds on:** [ADR-0069](0069-the-phone-is-the-hub-and-the-browser-calls-it-by-code.md)
  (the pairing key beside the log), [ADR-0070](0070-your-own-key-and-the-core-never-holds-it.md)
  (the keyring)

## Context

Until 18 Oct 2026 the manifest said nothing about backup, so Android's
defaults applied: everything in the app's private storage went to cloud
backup and to a phone-to-phone transfer. Two things were wrong with that.

- **The keyring could not survive it.** `constellation.secrets` is encrypted
  with an Android Keystore key, and a Keystore key never leaves the phone that
  made it. Restored on a new phone, the file is ciphertext with no key: the AI
  key and the party session simply fail to open, on the first launch of the
  new phone.
- **Nobody had decided** whether the log - every note, every save, every
  review - should leave the phone at all, and the default decided it.

Android's cloud backup is end-to-end encrypted with the phone's screen lock
when the phone has one (Android 9 and up). It holds 25 MB per app.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **The log travels; secrets and this phone's own state stay** (the owner's pick) | A new or reset phone has the second brain back; nothing secret is carried | The 25 MB cloud limit: a log larger than that stops being backed up, silently, by Android |
| Nothing through Android backup | Nothing leaves the phone that way | A lost or reset phone loses everything that was not exported by hand |
| Android's defaults | Nothing to write | The keyring restored as unreadable ciphertext; refetchable content spending the 25 MB |

## Decision

1. **`android:dataExtractionRules`**, one file (`res/xml/backup_rules.xml`)
   for cloud backup and for phone-to-phone transfer.
2. **Travels:** `files/ops.jsonl` and `files/settings.json` - and anything else
   the app writes later, unless it is added to the list below.
3. **Stays:** the Keystore-encrypted keyring (`constellation.secrets`), the
   browser pairing's key (`link.json`), the keyring's fallback file
   (`keyring.json`), this phone's launch record (`launch.json`), the reminder
   alarms (`nudges`), the widget's copy (`constellation.glance`), the content
   cache (`content/`) and the share image. On a new phone the reader enters
   their AI key again and signs back in to the party.
4. **Cloud backup only when Android can encrypt it end to end**
   (`disableIfNoEncryptionCapabilities`). On a phone with no screen lock,
   nothing goes to the cloud.
5. **The export stays** (`nogging-log-*.jsonl`, the archive): it is the way
   past the 25 MB limit, and the only way to another platform.

## Consequences

- **A new phone has the second brain back**, once Android's restore finishes,
  with the keyring empty rather than broken.
- **Rule 2 is what makes this safe**: every projection is rebuilt from the log
  on the new phone, so nothing derived needs carrying.
- **The 25 MB limit is real** and Android does not say when it is reached. A
  log measured in tens of megabytes needs the export, or sync (ADR-0022) - and
  You should one day say how large the log is.
- **The Data safety form** is unaffected: Android's backup is the platform's,
  not collection by this app.
- **A new file in app storage travels by default.** One that is a secret, or
  is this phone's own, has to be added to `backup_rules.xml` in the same
  change.

## Revisit when

- A reader's log approaches 25 MB.
- Sync ships, and the server becomes the way a new phone gets its log.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
