# Saekhi - privacy policy (DRAFT)

> **Draft, written from the code on 18 Oct 2026 for the owner to read, correct
> and publish** (`docs/runbooks/ship-it.md`, stage 3). Nothing here is
> published until the owner puts it on the site. Every bracketed item is the
> owner's to fill in. If the app changes what leaves the phone, this changes
> in the same release.

**Who we are.** Saekhi is made by Abhishek Jhajhria, India.
Contact: [contact address].

## The short version

Saekhi keeps your notes, what you save, and what you study **on your phone**.
It has no analytics, no advertising and no tracking of its own. Four
optional features send something off the phone, and only after you turn them
on. You can turn each of them off, and delete what they sent. A few things
the phone fetches from the internet are listed below, with what each one sees.

## What stays on your phone

- **Your notes, saves, highlights, tasks, reviews and settings.** They are kept
  in the app's own storage. If your phone has a screen lock, Android may back
  them up, end-to-end encrypted, so a new phone has them back; your keys and
  passwords are never backed up.
- **What you record.** The microphone is used only while you record, and the
  audio is turned into words on your phone and then deleted.
- **What you share or keep from the screen.** A screenshot you share to
  Saekhi, a screen you keep with the *Keep the screen* tile after Android
  asks you, or - if you made Saekhi your phone's assistant - the screen you
  are on when you hold the power button, is read on your phone. An image is
  deleted once it has been read; password fields are never read. Nothing is
  saved until you tap *Keep*. When you share several images at once, each is
  read only when its own review opens, ten at most per share.
- **Pictures you choose, and a folder you link.** *From your photos* opens
  Android's own picker, and only what you choose is handed to Saekhi. If
  you link your Screenshots folder, Saekhi looks at which pictures in it
  are new - by name and date, and only while the app is open - and reads one
  only when you review it. Nothing is moved or deleted, and *Stop* hands the
  folder back.
- **PDFs and bookmark files.** A PDF you share or choose is read on your
  phone - its own text, or its pages read as pictures - and only the words
  you keep are saved, as a note; the file is not kept. A bookmarks file you
  bring in becomes links to read later; no page is fetched until you open
  it.
- **Asking what you kept.** A question you type on your Desk is answered on
  your phone from your own notes and saved pages. If you turn on *Word
  answers from your notes* and tap *Word this with your AI*, only the few
  passages that answer cites are sent to the AI provider whose key you saved.
- **Scanning a page.** *Scan a page* opens Google Play services' document
  scanner, which takes the photo; Saekhi reads the scanned pages on your
  phone and keeps only the words you keep.
- **Study mode.** If you allow it, Saekhi can turn on its own Do Not
  Disturb mode for a study block you planned, only when you tap Start, until
  the block ends or you end it. It uses Android's Do Not Disturb access, which
  you grant and can take back in Android's settings; nothing leaves the phone.
- **Words you select.** *Keep in Saekhi* in another app's selection menu
  hands over only the words you selected, when you choose it; nothing is
  changed in that app.
- **The clipboard.** Read only while Saekhi is open, only if you allowed it,
  and nothing is saved unless you tap *Keep*.
- **Sleep**, **steps** and **workouts** (from a watch or a fitness app that
  shares with Health Connect: when each ended, how long, and what kind),
  **today's screen time**, and **which apps** it went to (the top few, by
  name and minutes), each only if you turned it on. They are read on your
  phone to plan your day and are not kept, sent or shared.
- **Your calendar's busy times**, only if you turned on *Plan around your
  calendar*: when each event starts and ends, never its name, place or who
  is there. Read on your phone to plan around and not kept.
- **Sleep sensed by the phone**, only if you turned on *No watch? Let the
  phone tell*: Google's Sleep API tells Saekhi when the phone thinks you
  slept. Those times are kept on your phone for fourteen days and deleted
  when you turn it off.
- **Messages while you're busy**, only if you turned on *Messages while
  you're busy* and gave Saekhi notification access in Android's settings.
  During a class, the gym, a busy hour in your calendar, Study mode, a
  practice session or your sleep hours - **and at no other time** - Saekhi
  reads who wrote and what the notification shows, from WhatsApp, Messages,
  Telegram, Signal, Instagram, Messenger and Discord, to tell you afterwards.
  That is kept on your phone for a day, then deleted, or when you tap
  *Done*; it is never sent anywhere. Android hides login codes from it.
- **Busy replies**, only if you turned on *Tell them you're busy*: to the
  people you picked from your contacts - never a group, an unknown number
  or a business - Saekhi sends your own words with the time you are free,
  once each while you are busy, through the app they wrote from. Saekhi
  reads only the name and number of each person you pick; the list is kept
  on your phone and never sent.
- **Texts you ask for**, only if you turned on *Send texts for me* while
  Saekhi is your phone's assistant: a message you asked Saekhi to send to
  someone on your list goes as an SMS from your phone, after a few seconds
  in which you can undo it. Otherwise a message opens in your own app for
  you to send.
- **Dates in your notes.** Found on your phone. *Add to calendar* opens your own
  calendar app.
- **Other apps' dictation, if Saekhi is your phone's assistant.** Android
  routes the microphone button of other apps' keyboards through the
  phone's assistant. While Saekhi holds that role, the words pass through it
  to Android's own speech recogniser and back to the app you are typing in;
  Saekhi keeps nothing of them.

## What can leave your phone, and only if you turn it on

1. **Studying with someone.** If you join a party, our host [party host
   address] keeps your party code, who you study with, and the boxes you share.
   A box is sealed on your phone so that only the person you shared it with can
   open it; the host cannot read it. Delete your account in the app (*Delete
   your account*) or at [deletion page URL], and the host deletes your code,
   links and boxes.
2. **Connectors.** If you connect an AI app to what you studied, to your
   notes or to your day (what is left of today, the week ahead and what is
   due - never a calendar event's name or your exam's date) - each one a
   separate permission - an encrypted copy is kept on our
   connector host [connector host address] for the AI app you chose to read.
   Turn a connector off and it is no longer offered.
3. **Your own AI key.** If you add a key for an AI provider (for example
   [providers offered]), the text you ask about is sent from your phone to that
   provider, under their terms, when you ask. Your key is kept in your phone's
   secure keystore and is never sent to us.
4. **Saekhi Horizon.** If you choose Horizon instead of your own key, the
   text you ask about goes from your phone to our relay [Horizon address],
   which passes it to the AI provider and returns the answer. The relay keeps
   nothing you asked or were answered; it counts how many answers a random
   number made on your phone used today, so no one uses more than their
   share. If you tap *Report this answer*, the answer and the reason you
   chose are kept for 90 days, without that number, so we can look into it.

## What the phone fetches, and what each fetch sees

These are requests your phone makes; none of them carries your notes, your
day or what you have learned.

- **The study material.** The roadmaps and questions for the exam you chose
  come from our content host [content host address], which sees your phone's
  IP address and which file was asked for.
- **A link you share or keep.** Saekhi fetches that one page, once, so its
  words can be searched on your phone. The site sees your phone's IP address
  and the page asked for, as it would if you opened it.
- **The voice model.** If you turn on speaking to Saekhi, the speech model
  downloads once from Hugging Face (huggingface.co), which sees your phone's
  IP address and the file asked for. After that, speech is turned into words
  on your phone.
- **Reading text in pictures.** Saekhi reads text in screenshots, kept
  screens and scans with Google's ML Kit, on your phone; the picture is never
  sent. ML Kit itself sends Google information about the device, the app and
  how ML Kit performed (for example the phone model, the app's version and
  whether reading succeeded), as Google describes in its ML Kit terms. It
  does not send the picture or its words.

## What we never do

We do not sell data, show ads, or use analytics or tracking SDKs of our own.
We do not read other apps' screens without you asking each time, or their
notifications except as *Messages while you're busy* says above, after you
turned it on.

## Children

[Statement about the minimum age, decided by the owner.]

## Changes

We will update this page when the app changes what it does with data, and say
what changed and when.

*Last updated: [date of publication].*
