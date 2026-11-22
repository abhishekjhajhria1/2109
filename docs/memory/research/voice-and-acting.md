# Voice, and doing things on the phone for the reader (researched 22 Nov 2026)

The owner asked, 22 Nov 2026: *"do research on wisprflow and raven phone how
they do automate things in phones like on voice commands... How we can do
almost everything for our user"*. Read `raven.md` first: Raven was studied on
9 Nov and its shape is built (ADR-0157). This file adds Wispr Flow, what Raven
has shown since, and the routes an Android app actually has for acting. What
is a vendor's claim and what was observed is marked.

## 1. Wispr Flow: voice as the way you type, everywhere

**What it is.** Dictation that works in every app. It writes text and nothing
else: every page describes inserting text into the field you are in, and
leaves sending to you ("Read it before sending or sharing").

**How it gets into every app.**
- **Android**: a floating *Flow Bubble* over your own keyboard. It is shown
  only while a text field is focused and the keyboard is up. It uses the
  draw-over-other-apps permission, an accessibility permission (its help pages
  mention "re-grant accessibility") and clipboard paste. If inserting fails,
  the text goes to the clipboard.
- **iPhone**: a replacement keyboard that needs Full Access, with a
  microphone key.
- It hides itself in password, number and phone fields and in banking apps,
  and does not read those for context.
- A session is capped at 5 minutes. A hands-free lock means you don't have to
  hold the button.

**What makes it feel magic.** These are claims from its own pages; one
reviewer saw the corrections work.
- Fillers removed ("um", "uh").
- Punctuation inferred from pauses and tone.
- **Self-corrections understood**: "Let's meet at 4 pm, actually 3 pm"
  becomes 3 pm.
- Spoken lists become numbered lists.
- A personal dictionary that learns names and jargon.
- Snippets.
- More than 100 languages.
- With a switch you can turn off, it **reads a little of the app you're
  dictating into** so names come out right.
- **Command Mode** (Mac and Windows only, paid, experimental): select text and
  say "make this more formal", and the selection is rewritten.

**The trade-off it made.** All transcription runs in the cloud; it doesn't
work offline. Privacy comes from two switches: "Improve the model for
everyone" and "Dictation cloud storage". With both off, nothing you say is
used for training and the audio is deleted once transcribed. Pricing: free
with a weekly word limit, then about $12-15 a month.

**What Saekhi takes from it.**
1. Voice has to be reachable from anywhere, not only inside our app.
2. Turning speech into clean words is where the magic shows. That means fillers
   removed, self-corrections followed ("Tuesday, no, Wednesday") and lists
   kept as lists. This belongs in the core next to `brain_polish`, which
   already exists.
3. Never act on dictated words without the reader seeing them. Flow doesn't
   act at all.

**What Saekhi does differently.** Flow sends audio to its servers. Saekhi's
recogniser is Android's on-device one (`Speech.kt`,
`createOnDeviceSpeechRecognizer`), so the sound never leaves the phone. That
is a real difference worth saying out loud.

## 2. Raven, since 9 Nov

Its pages are the same story with nothing new shown:
- **No working device shown.** The design "isn't final" and the hardware is
  being made "with hardware partners".
- Its about page claims first test devices shipped in October 2026. No
  footage.
- **Voice is not specified.** The tasking shown is typed ("Give it the job").
  "Dictation" is mentioned only for the early phone, and the hackathon where
  it began was a voice night.
- **How it acts is not disclosed.** The integrations it shows (Gmail, Google
  Calendar, Slack, Notion, Drive, Teams, Salesforce, Asana, GitHub) are
  **account APIs in the cloud, not driving the phone's screen**. That is the
  realistic reading of "agents across your tools".
- Price: a $199 pre-order, then $99-199 a month including mobile service. No
  ship date.
- Still no privacy statement on the pages read.

**The lesson.** Raven "does everything" by owning the phone *and* connecting
to your accounts in the cloud. An app on someone else's phone can't take the
first route. It can take the second, at a cost (see 3.4).

## 3. How an Android app can actually do things, November 2026

Each route below is ranked by how much it lets Saekhi do and what Play
allows.

| # | Route | What it does for the reader | Play | Saekhi today |
|---|---|---|---|---|
| 3.1 | **The core's own actions** | Tick a task, mark a class, log the gym, spending, practice, a rule, a plan, a what-if | yes | **Built**: ADR-0165, read by the small model ADR-0180 |
| 3.2 | **Handing to another app with everything filled in** (intents, deep links) | Set an alarm or timer, call someone, open WhatsApp to a person with the text written, add a calendar event, navigate, email a draft, pay by UPI (`upi://pay`, the reader enters the PIN) | yes, no declaration | Partly: draft, event and plan (ADR-0157), WhatsApp link (dec-flutter-first) |
| 3.3 | **Replying from a notification** (`RemoteInput`) | Answer a message without opening the app | yes, with notification access | **Built**: busy replies, ADR-0182 |
| 3.4 | **Account APIs in the cloud** (Raven's route) | Read and draft mail, move meetings, post to Slack, tasks in Notion | yes | Not built: `q-gmail-route`. Needs Horizon's loop (M57) and a server. Gmail's restricted scopes need Google's paid security assessment. Calendar and Notion are lighter. |
| 3.5 | **Being the phone's assistant** (`VoiceInteractionService`) | A long press on power, wherever the reader is, opens Saekhi with the screen and the **microphone**. SMS sent as the assistant | yes; the reader grants the role | **Built for the screen** (ADR-0114). The voice half of that press isn't used yet |
| 3.6 | **AppFunctions** (Android 16+, "an on-device MCP") | Apps publish functions any agent can call: book, order, add | experimental; in the preview only Gemini calls them (sources disagree, **UNCONFIRMED**) | Not built. Watch it, and publish Saekhi's own functions when it opens (`q-mcp-both-ways`) |
| 3.7 | **Driving other apps' screens** (Accessibility). Gemini's task automation and Rabbit work this way | Taps through any app | **No**: since January 2026 Play bars it for apps that "autonomously initiate, plan and execute actions" (`android-play.md`, ADR-0114) | Refused. A sideloaded build could, but Play is the store |
| 3.8 | **MCP to services** (Swiggy, Zomato) | Order food, book | depends on each service | `q-mcp-both-ways`: Zomato admits no third parties; Swiggy's programme takes applications |

**What follows.** "Almost everything" on a phone Saekhi doesn't own is
3.1 + 3.2 + 3.3 + 3.5, reached by voice from anywhere. One tap goes where
other people or money are involved. That covers most of what Raven's demo
shows except acting inside Gmail and Slack (3.4), which needs a server and
Google's review. 3.7 is the only route that does truly everything, and Play
bars it.

## 4. Recommendation: *Say it*, from anywhere

1. **The front door.** Holding power, which Saekhi already answers as the
   phone's assistant (ADR-0114), opens a listening sheet over whatever app is
   on screen. The same sheet opens from the Today widget's mic and from Ask's
   mic. Recognition stays on-device (`Speech.kt`).
2. **Clean words** in the core: fillers, self-corrections, lists, and the
   reader's own names learned from their log. This is Flow's magic without
   sending audio anywhere.
3. **One sentence, one offer.** The small model (ADR-0180) and the deeds
   (ADR-0165) turn the words into the core's actions. **Ten handoffs from 3.2
   join them**: alarm, timer, call, message a person (WhatsApp or SMS), event,
   navigate, email, UPI pay, open an app, note. Each is shown as a card with
   *Do it*. Alarms and timers are the reader's own phone, so they could run
   with no tap. Anything that reaches another person or money waits for one
   tap.
4. **The screen, when asked.** "Remind me about this tomorrow" while looking
   at a chat uses the assistant's screen text (ADR-0114). The press is the
   asking, so rule 4 holds.

Speech-to-text was parked by the owner on 5 Nov (`dec-speech-later`). This
reopens it, so it is their call.

## Sources

- Wispr Flow for Android: https://wisprflow.ai/android
- What is Flow: https://docs.wisprflow.ai/articles/2772472373-what-is-flow
- Use Flow hands-free: https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free
- Pricing: https://wisprflow.ai/pricing - Privacy: https://wisprflow.ai/privacy
- Command Mode: https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode
- 9to5Google, 23 Feb 2026: https://9to5google.com/2026/02/23/flow-dramatically-improves-android-voice-typing-without-replacing-gboard/
- Raven: https://ravenphone.com/ , https://ravenphone.com/checkout/ , https://ravenphone.com/about-us/ , https://www.ycombinator.com/companies/ravenphone
- Android AppFunctions: https://android-developers.googleblog.com/2026/02/the-intelligent-os-making-ai-agents.html , https://android-developers.googleblog.com/2026/05/android-ai-intelligence-system.html
- Siri App Intents and onscreen awareness (preview, iOS 27.3): https://macworld.com/article/3276244/with-ios-27-3-the-siri-ai-floodgates-are-about-to-open.html
