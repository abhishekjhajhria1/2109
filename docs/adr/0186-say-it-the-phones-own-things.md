# ADR-0186: Say it - the phone's own things, said and done on a tap

- **Status:** Accepted - 22 Nov 2026. Built the same day: spoken
  corrections in `crates/core/src/voice.rs` (`corrected`), four new jobs
  in `crates/core/src/jobs.rs` (`Alarm`, `Timer`, `Directions`, `Call`),
  carried over the wire (`job_with`), drawn and handed on by `JobCard`
  (`app/lib/screens/chat.dart`), a hold-to-talk microphone in Ask's box,
  the Say it sheet offering what it heard, and the clock's two intents
  (`Appointments.kt`, `SET_ALARM`). Both phone cores and the extension's
  core rebuilt and stamped. **Not on a device.** Reopens
  `dec-speech-later` (5 Nov 2026), at the owner's word.
- **Date:** 2026-11-22
- **Deciders:** the owner, with Claude. On 22 Nov 2026 the owner asked for
  research on Wispr Flow and Raven, and *"How we can do almost everything
  for our user"*. The research recommended *Say it* (
  `docs/memory/research/voice-and-acting.md` §4), and asked whether voice
  should come now. The owner answered *"Ok do it"*.

## Context

Saekhi already turned typed words into the core's own changes (ADR-0165),
read loose sentences with its own small model (ADR-0180), and handed drafts
and events to the reader's own apps (ADR-0157). It already had on-device
speech recognition (`Speech.kt`), used only to keep a thought as a note.

What it could not do was the everyday thing people say to a phone: *wake me
at 6:30*, *a timer for 25 minutes*, *take me to the library*, *call Mum*. On
a phone Saekhi does not own, these are done by the clock app, the maps app
and the dialler. Android lets any app hand them over with an intent, with
the reader confirming in that app or with one tap here. Driving another
app's screen is barred by Play for apps that act on their own (ADR-0114,
`android-play.md`).

The research also found what makes voice feel effortless (Wispr Flow):
fillers removed and self-corrections understood. Flow does this in the
cloud. Saekhi's recogniser is on the phone, and the sound never leaves it.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Jobs read by the core, handed on by intent, each on one tap** (chosen) | The three surfaces agree on what was asked (rule 3). No new op, no schema change, no permission beyond `SET_ALARM` (granted at install). Nothing happens without a tap | The clock app may still show its screen; calling a name works only for people the reader already picked |
| Let the phone's small model choose the action | Reads looser wording | A model guessing an alarm time is worse than a rule that reads it or says nothing; ADR-0180 already sends what rules miss to the model |
| Set alarms through Saekhi's own notifications | No clock app needed | A second alarm system the reader cannot see in their clock; Saekhi's reminders already exist for tasks (ADR-0122) |
| Read the reader's contacts to call any name | "Call Riya" always works | `READ_CONTACTS` for one feature, and every name on the phone read; the people picked for busy replies (ADR-0182) already have numbers the reader chose to give |
| Make the power-button press open Ask listening | Say it from anywhere, in one press | It changes what the press does today: keep the screen (ADR-0114), which the owner chose. **Left for the owner** (below) |

## Decision

1. **Spoken corrections, in the core.** `voice::corrected` keeps the second
   of two times or two days on either side of *actually*, *no*, *sorry*,
   *wait* or *I mean*: *"at 4 pm, actually 3 pm"* becomes *"at 3 pm"*.
   Anything else passes through as said. `polish` and `jobs::read` both
   apply it.
2. **Four new jobs**, read by rules, with the receipt of steps every job has:
   - `Alarm { hour, minute, label }` from *wake me at*, *set an alarm for*
     and similar. A time without am or pm is the next one to come;
     `0545` and `07:00` are a 24-hour clock. Signed by the Keeper.
   - `Timer { seconds, label }` from *set a timer for*, *25 min timer* and
     *half an hour*. Signed by the Keeper.
   - `Directions { place }` from *navigate to*, *take me to* and similar.
     Signed by the Planner.
   - `Call { who, number }`: a number said (6 to 15 digits) is dialled
     as said. A name is matched only against the people the reader picked
     (ADR-0182); no other contact is ever looked up. Signed by the Writer.
3. **Handed on, on one tap.** *Set alarm* and *Start timer* send the
   clock's own intents (`SET_ALARM`, `SET_TIMER`, `EXTRA_SKIP_UI`). *Open in
   Maps* sends a `geo:` intent and *Call* opens the dialler, both as
   before. Nothing is written to the log: the clock, maps and phone apps
   keep what they do, and Saekhi keeps nothing.
4. **Two ways to say it.**
   - **Ask's box**: a microphone, held. Let go, and what was heard is
     polished by the core and asked at once. Ask writes nothing on its own,
     since every answer is an offer for a tap, so no second tap is needed to
     send.
   - **The Say it sheet** (the launcher's *Say* shortcut, the mic widget and
     the capture sheet): what was heard is still editable, and a job or a
     change to the day is now offered above *Keep it*.

   Both stay hold-to-talk, never a toggle, so a microphone is never left open.
5. **One channel, whoever listens.** `Dictation.start` takes the
   recogniser's events back, so the sheet closing never deafens Ask.

## Consequences

- *"Wake me at 6:30"*, *"25 minute timer"*, *"take me to Connaught Place"*,
  *"call Mum"* and *"dial 98765 43210"* work by typing or by voice, with
  the same reading on every surface.
- **It can't call anyone the reader did not pick.** That is deliberate, and
  the card says so instead of failing silently.
- **It can't set an alarm without the clock app.** On a phone with none,
  the button says *No clock app took it*.
- It does not order food, book a cab or pay. Those wait for MCP servers or
  hand-offs (`docs/memory/research/mcp-apps.md` §3-6) and a tap before money
  moves.
- Found while testing, and fixed: `Job.parse` read a job's numbers with the
  text-only helper, so an event's length always came through as null and the
  card showed 60.

## Left for the owner

- **The power button.** Today a press keeps the screen (ADR-0114). It could
  instead open Ask listening, with *Keep this screen* one tap away.
- **Hindi and Hinglish speech.** The recogniser follows the phone's own
  language. The rules read English; Hinglish text goes to the phone's
  model (ADR-0180).

## Revisit when

- The power-button choice is made.
- A reader's log of declined or failed hand-offs shows a phrasing these rules
  miss often. That calls for more phrasings, not a model.
- Android's AppFunctions opens to apps like Saekhi, which would let it act
  inside other apps without an intent.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
