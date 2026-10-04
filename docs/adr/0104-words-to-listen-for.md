# ADR-0104: Words to listen for, and a line to come back to

- **Status:** Accepted — begun 29 Sep 2026, **built 4 Oct 2026**:
  `KeywordsSet` (in the same schema step as ADR-0103), `keywords::hits` in the
  core and on both boundaries (byte-compared), the words on You, the lines
  listed under a recorded transcript and on a kept note, and a line turned
  into a task at a time the reader picks. Run on the emulator through a typed
  note; **a transcript recorded in the room has not been tried**, because the
  emulator holds no voice model. In a transcript not yet kept the lines are
  listed and not actionable - a line to come back to points at a note, and the
  note it opens into offers them
- **Date:** 2026-09-29
- **Deciders:** the owner (*"let user add key words so once those are
  detected show user the lines and areas of transcript where they were and let
  user select line and then time when user would like to be reminded of
  them"*, 29 Sep 2026), with Claude
- **Builds on:** [ADR-0072](0072-the-recogniser-is-replaceable-and-the-syllabus-biases-it.md)
  (recording the room), [ADR-0103](0103-tasks-and-a-day-the-core-plans.md)
  (tasks)

## Context

*Record the room* turns a lecture into a transcript, and a forty-minute
transcript is a wall. The lecturer said "this will be in the exam" twice and
"assignment" once, and the reader wants those three places without reading
the wall. The owner asked for words the reader chooses, the lines they occur
in, and a reminder on a chosen line at a chosen time.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keywords held by each surface | Nothing new in the log | The browser and the phone would watch for different words; the words are how the reader wants the app to behave, which is what the log's intents are |
| A new reminder op for note lines | Direct | A second kind of reminder beside ADR-0066's, and a reminder on a line is a thing to do at a time - which is what a task is |
| **The words as one op; hits found by the core; a chosen line becomes a task planned at the chosen time, pointing back at the line** (chosen) | One list of words everywhere; the reminder joins the day plan like everything else | A task per remembered line |

## Decision

1. **`KeywordsSet { words }`** - the whole list, superseding the last. Words
   or short phrases, trimmed, at most 24, each at most 40 characters; case and
   accents are ignored when matching. Absence is no words.
2. **The core finds them** (`keywords::hits`): the text is split into lines -
   sentences in a transcript that has no line breaks - and every line holding
   one of the words is returned with its number, its text and which words. A
   word matches whole words only: *exam* does not match *example*.
3. **In a transcript**, before or after it is kept, the lines are listed
   under the transcript with the words marked. **In kept notes**, the same
   search runs across every note and lists each hit with its note.
4. **A line to come back to** is a task (ADR-0103): *Come back to: "…the line…"*,
   planned at the time the reader picks, with the note and the line as its
   source. The day plan places it; the reminder is the plan's nudge.

## Consequences

**Easy:** the three places in a lecture that matter are three taps away, and
coming back to one is scheduled like every other thing the reader means to do.

**Hard:** a recogniser that mishears a keyword misses it; the words bias
nothing in the recogniser yet (ADR-0072's syllabus bias is the model for
that, and a later change).

## Revisit when

- Readers add words that are not in the recogniser's vocabulary and never
  match - then the words should bias recognition too.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
