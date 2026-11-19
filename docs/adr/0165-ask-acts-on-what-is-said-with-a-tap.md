# ADR-0165: Ask acts on what is said, with a tap

- **Status:** Accepted - 11 Nov 2026. Built the same day; tested in the
  core, at the wire and in Ask, and walked through the real app with the
  real core on a host. **Not yet on a device.**
- **Date:** 2026-11-11
- **Deciders:** the owner, with Claude. Their words, 10 Nov 2026: *"make
  our app do more and more"*; 11 Nov 2026: *"And please add alot of
  functionality"*.
- **Builds on:** ADR-0030 (a proposal back, written only on a confirm),
  ADR-0124 (answers from a notification), ADR-0145 (attendance), ADR-0146
  (the exercise week), ADR-0153 (practice), ADR-0163 (Ask answers about the
  day)

## Context

ADR-0163 let Ask *answer* about the day and said plainly that it did not
yet *act*. A student telling an assistant *"gym done"* or *"I attended
Physics"* expects it to be so. Until now each of those meant finding the
right screen and the right row.

## Decision

### 1. Six things a student says, each one change

`crates/core/src/deed.rs` reads the words; `Session::deed` finds what they
name in the log and words the offer.

| Said | Offered | The op, on the tap |
|---|---|---|
| *done with the fee*, *I finished the lab report* | *Mark "Pay the fee" as done?* | `TaskDone` |
| *remove lab report from my list*, *take milk off my list* | *Take "Lab report" off your list?* | `TaskDropped` |
| *I attended Physics*, *I was at Physics* | *Mark Physics as attended today?* | `ClassMarked { attended: true }` |
| *I missed Chemistry*, *bunked Chemistry* | *Mark Chemistry as missed today?* | `ClassMarked { attended: false }` |
| *gym done*, *I did my workout* | *Log today's session, 45 min?* | `ExerciseLogged` |
| *skip gym today*, *no gym today* | *Skip today's session? It is placed again later in the week.* | `ExerciseSkipped` |
| *45min of guitar*, *I practised guitar for an hour* | *Log 45 min of Guitar?* | `Practised` |

### 2. It proposes; the tap writes

- The core returns the question, the button's words, what to say
  afterwards, and **the whole op, unwritten**. The Ask screen shows the
  question with one button and the line *"Nothing changes until you
  tap."*
- The op is appended only when that button is tapped, once. This is rule 4
  and ADR-0030 unchanged: a mis-heard sentence costs nothing, because the
  offer names exactly what it will do - the task's own title, the course's
  own name.
- **No new op and no schema change.** Every deed is an op the log had.

### 3. What it will not take for a deed

- **A question.** Words ending in a question mark or opening with a
  question word are left for ADR-0163: *"Can I miss Physics?"* is asked,
  *"I missed Physics"* is said.
- **Words that name nothing the log holds.** *"I attended Biology"* with no
  such course, *"gym done"* with no exercise plan: no offer. The words go on
  to the list, the search and what was kept, as before. Nothing is invented
  to make the sentence fit.
- **A task it cannot place.** A task is matched by the words it shares with
  the titles on the list; fewer than half the words said found in any
  title is no match. A tie goes to the soonest.
- Anything over twelve words.

### 4. Where it sits in Ask

A job (ADR-0157), then **something said to be done**, then a question about
the day (ADR-0163), then the list, what was kept and the search. A deed is
read before a day question because *"I attended Physics class"* names a
class and asks nothing.

## Options considered

| Option | Why not |
|---|---|
| Write the op at once and offer Undo | Faster by one tap, but a class marked or a session logged has no undo op, and a wrong match would be a wrong fact in an append-only log |
| A model to parse any sentence | The six sayings above are most of what a student says about a day. A model is the step after: it parses what these rules miss, and the core still makes the offer (`dec-core-decides-ai-words`) |
| Move and re-time tasks (*"move the gym to tomorrow"*) now | Needs the date reader and a view of what the move displaces; its own step, next |

## Consequences

- Ask now answers about the day and acts on it, with no model and no
  network.
- The offer is the place a spoken command will land when speech returns:
  hear it, show the question, one tap.

## Not done, said plainly

- **Not on a device.**
- **English only**, and only the sayings in `deed.rs`'s tests.
- **Moving things in time is not here**: *"move X to tomorrow"*, *"push
  the gym to 6"*.
- **No undo** in Ask for a change made. A task marked done can be un-ticked
  on the list; a class or a session cannot be un-marked from here.
- A session said to have happened is logged for **now**, not for an
  earlier time said in the words (*"I did gym this morning"*).
- Marks, grades, sleep and notes cannot be said yet.

## Revisit when

- Testers say things it does not read: add the saying and a test.
- Moves are built (the next step), or speech is unparked.
