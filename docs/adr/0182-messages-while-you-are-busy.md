# ADR-0182: Messages while you're busy, and texts you ask for

- **Status:** Accepted - 15 Nov 2026. Built the same day: the core's busy
  stretches, replies and digest tested, the C boundary through the real core,
  the digest card and Ask's send in widget tests, the Android side compiled.
  **Not on a device**: no message has been caught or answered on a phone.
- **Date:** 2026-11-15
- **Deciders:** the owner, with Claude. Asked on 15 Nov 2026: *"can we make
  our app do things for user like messaging someone or answer or reply text s
  or other things if users bussy that too made very perfectly with security
  and things in mind"*. Offered the choices, the owner chose: busy replies
  **only to people the reader picks**; sent **when Saekhi knows the reader is
  busy, and while they work towards a goal**; and Saekhi **may send a text
  itself**, telling the reader *"how many people sent messages and about what
  and how saekhi dealt with them or would like to deal with them"*.
- **Builds on:** ADR-0157 (drafts and replies handed to the reader's apps),
  ADR-0114 (Saekhi as the phone's assistant), ADR-0128 (Study mode),
  ADR-0146 (classes and calendar busy times), ADR-0156 (sleep hours),
  ADR-0172 and ADR-0162 (practice placed and timed). **Carries out** the
  planned M30 (*the opt-in notification catch, which reads before a tap and
  says so out loud*) for messages only; ADR-0134 stays unwritten for the rest.
- **Schema 34**: `Signal::Messages` and `ActingAllowed { act, allowed }` with
  `Act::BusyReplies` and `Act::SendSms`, widenings.

## Context

A student in a lecture or asleep gets a message from home and cannot
answer; the person waits, worries, writes again. Saekhi already knows when
its reader is busy - the timetable, the gym, the calendar's busy hours, the
sleep hours, Study mode, a practice clock - and already drafts messages and
suggests replies (ADR-0157). It could not see a message arrive, and could not
send one.

What Android and Play allow, checked 15 Nov 2026:

- **No app may send a WhatsApp message on its own.** A `wa.me` link only
  fills the chat box; the reader presses Send.
- **A notification's own Reply button** (`RemoteInput`) can be pressed by an
  app with notification access - the way auto-responders and Android Auto
  answer. That access is Android's special setting, granted by the reader;
  Android 15 hides login-code notifications from it.
- **Sending an SMS without the messaging app** needs `SEND_SMS`, which Play
  allows only to the phone's default SMS, phone or **assistant** app, with a
  declaration Play reviews.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Busy replies through the Reply button, to picked people, only in busy stretches; a digest with replies to tap; SMS only as the assistant** (chosen) | Answers for the reader when they cannot; nothing read outside busy time; nothing a message says ever acts | Reads before a tap - AGENTS.md rule 4's line, crossed and said out loud; needs notification access; SMS needs Play's declaration |
| A model writes and sends real answers | Feels most capable | A message is anyone's words: text "send me your notes" and a model obeys. Wrong words go to real people, unseen |
| Read every message all day for a richer assistant | More to work with | Reading a whole social life to save a tap; the busy stretch is the reason, so it is the limit |
| Only the one-tap hand-off, no listening | No reading at all | Nothing happens while the reader is busy, which is the ask |
| Keep who was messaged in the log | Auditable | Other people's names, forever, in an append-only log (ADR-0033's reason) |

## Decision

1. **Two yeses, each an op, each withdrawable.** `SignalAllowed { messages }`
   lets the phone read message notifications; `ActingAllowed { busy_replies
   }` lets it answer them, and counts only beside the first (an answer is to
   a message read). `ActingAllowed { send_sms }` lets it send a text the
   reader asked for. Android's own notification access and SMS permission
   are asked at the tap that needs them.
2. **The core decides when and what** (`crates/core/src/busy.rs`). Busy is a
   class, the exercise session or a calendar-busy block from today's plan,
   and the sleep hours the reader said; the phone adds Study mode and a
   running practice clock, which only it knows. The reply is **the reader's
   own sentence** with `{until}` filled in - default *"Can't reply right now
   - I'm busy till 11:00 am. I'll get back to you."* - one SMS long, never
   where they are, never what the class is called, never anything from the
   message.
3. **The listener follows the core while the app is closed**
   (`MessageWatch.kt`). It reads a notification only when reading is allowed,
   the reader is busy now, and the app is WhatsApp, Messages, Telegram,
   Signal, Instagram, Messenger or Discord. It keeps who, the app, the text
   and the time on the phone for a day (`noBackupFilesDir`) and nothing else
   anywhere. A message from a **picked person, not in a group**, gets the
   busy sentence through the notification's own Reply button **once per busy
   stretch**; the reader's own echoed message and summaries are ignored.
4. **The people are the reader's list, on the phone.** Picked one at a time
   with Android's contact picker - only that person's name and number reach
   Saekhi, no contacts permission - and never written to the log.
5. **Afterwards, Today says what happened** (*While you were busy*): the
   core's sentence (*"3 people wrote while you were busy. Mom was told you'd
   reply later."*), and each person's newest message with what kind it is,
   whether they were told, the replies `replies.rs` offers, and *Add to my
   list* for a request. **A reply goes only on a tap** - through the Reply
   button while it is there, else the reader's chat with the words in it,
   else the clipboard. *Done* deletes everything caught.
6. **Message someone** from Ask goes to the person when they are on the
   list with a number: with `send_sms`, Saekhi as the assistant and the
   permission, *Text Riya* sends after **five seconds to undo**; otherwise
   *Open in WhatsApp* opens their chat written. Anyone else: the share
   sheet, as before.
7. **A message's words never drive anything automatic.** They are shown to
   the reader and classified by the core's own rules to offer replies. No
   model reads them; nothing they say is done without the reader's tap.

## Consequences

- A reader in class or asleep has their people told, in their words.
- **Saekhi reads messages before any tap** during busy stretches - said in
  AGENTS.md rule 4, in Settings, and in the privacy policy.
- Notification access on an app installed outside Play needs Android's
  *Allow restricted settings* first; the Settings row says so.
- **Play's SMS declaration** is now on the store checklist; if Play refuses
  it, `SEND_SMS` comes out of the manifest and the hand-off remains.
- The digest is gone after a day; an older busy stretch cannot be recalled.

## Not done, said plainly

- **Not on a device.** Which apps' notifications carry a usable Reply
  button, and how WhatsApp names people and groups in them, is from their
  documented behaviour, not seen here.
- **Ask's "tell Riya I'll be late"** reaches the person only when the core's
  job reader takes the words as a message to someone (`jobs.rs`); new
  phrasings are not added here.
- **More intelligence** (*"We'd like to give saekhi more intelligence"*):
  the replies are the core's rules; the phone's own model or Horizon may word
  them better later, but never send without the tap (a new ADR).
- iOS: none of this exists there.

## Revisit when

- A phone shows an app whose Reply button refuses free text: list it as
  read-only, or drop it.
- Play refuses the SMS declaration: remove `SEND_SMS`.
- Readers ask for replies outside busy time: that is reading all day, and a
  new decision.

## Sources (15 Nov 2026)

- Play's SMS and Call Log policy: https://support.google.com/googleplay/android-developer/answer/10208820
- Android 15 hides one-time codes from notification listeners:
  https://www.androidauthority.com/android-15-sensitive-notifications-3416414
- WhatsApp click-to-chat fills a draft only:
  https://bird.com/explained/whatsapp/what-is-a-whatsapp-click-to-chat-link
- Replying through `RemoteInput`:
  https://developer.android.com/training/cars/communication/notification-messaging

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
