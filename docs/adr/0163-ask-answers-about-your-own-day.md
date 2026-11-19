# ADR-0163: Ask answers about your own day

- **Status:** Accepted - 10 Nov 2026. Built the same day; tested in the
  core, at the wire, in the Ask screen, and walked through the real app with
  the real core on a host. **Not yet on a device.**
- **Date:** 2026-11-10
- **Deciders:** the owner, with Claude. Their words, 10 Nov 2026: *"let's
  dive deeper and do whatever we can to make our app more Jarvis and make
  our app do more and more and increase our apps size to 200 mb with every
  function usable"*.
- **Builds on:** ADR-0103 (the day's plan), ADR-0129 (asking what you
  kept), ADR-0145 (attendance), ADR-0150 (Ask in the bar), ADR-0153
  (practice), ADR-0157 (jobs in Ask), ADR-0159 (the week ahead)

## What "more Jarvis" is taken to mean

The owner explains with examples, and an example is never the product
(`founder-advisor`). This one stands for an assistant that **knows your
day and can tell you about it**, has things ready before you ask, and acts
on what you say. The fictional name is never used in the app or in public.

## Context

Ask's own first line said *"About your day, your list and what you
kept"*, and it could not answer about the day. Typed words went four ways:
a job (ADR-0157), something for the list, a question for what was kept
(ADR-0129), or a search. *"What is due today?"* was sent to a search of
the reader's notes and came back with *"Nothing on this phone answers that
yet."* - from the app that had planned the day and knew exactly what was
due.

An assistant that cannot say what it knows does not feel like one, however
much it knows. And the answers were all already in the core: the day's
plan, the week ahead, the list, the timetable, the standings, practice.

## Decision

### 1. A fifth kind of answer: about the day

`crates/core/src/about.rs`, in two halves:

- **`read`** decides whether words are a question about the day and which
  one. It knows no facts.
- **The sayers** each take the facts they need and word the answer.
  `Session::about` gathers the facts; it is the only place that does.

| Asked | Answered from | For example |
|---|---|---|
| What's next? | Today's plan | *"Physics until 11:00 am, then Review at 11:15 am."* |
| What do I have today? | The plan and the week's line for today | *"Today: 2 classes · study · the gym."* |
| What's on tomorrow / on Friday? | The week ahead and the timetable | *"Friday: study · the gym. Due: Chemistry quiz."* |
| What does this week look like? | The week ahead | The week's own sentence, and a line a day |
| What's due? | Overdue tasks and the week's dated things | *"Next due: Chemistry quiz, on Friday. One more this week."* |
| Am I free at 5? When am I free? | The gaps in today's plan | *"No. Chemistry runs until 3:00 pm."* |
| When is my next class? | The timetable | *"Your next class is Chemistry at 10:00 am tomorrow."* |
| How's my attendance? Can I miss Physics? | The standings (ADR-0145) | *"Physics: 3 of 4 attended. Right on the line: don't miss the next one."* |
| What's on my list? | Open tasks | *"2 things on your list. First: Pay the fee."* |
| How much did I practise? | Practice (ADR-0153) | *"Guitar: 1 h 30 min this week over 3 days, 12 h in all."* |
| Anything to review? | The plan's review block | *"10 cards due. About 5 min."* |

- **No model, no network, no download.** It works on every phone, offline,
  and costs nothing to run.
- **Every word is the core's** (I-9). The Ask screen draws the sentence, a
  few lines under it, and a link to the place that shows the whole of it.
- **Nothing is written.** A question is a question.
- **It says so when it does not know.** *"No classes are set up yet. Add
  your timetable and they go into your day."* Never a guess.
- **"At 5" is read the way it is meant**: the next five o'clock still
  ahead in the waking day, the evening one once both have gone.
- **A calendar's busy time is never given a name** - the core was only
  told the time is taken (ADR-0146) - so it is *"Something in your
  calendar"*.

### 2. It is deliberately narrow

`read` leaves alone anything that mentions what was kept (*keep, save,
note, screenshot, pdf, link*), anything that opens with something to be
done (*remind, add, email, draft*), and anything over fourteen words. Those
go where they went before. A question it does not recognise is not
guessed at; it falls through to the kept-things answer and the search.

In Ask the order is: a job, then the day, then the list, what was kept and
the search.

### 3. The first thing Ask offers to try is the day

*"What's next?"* leads the examples on a first visit, in place of *"Explain
compound interest"*.

## On 200 MB

The owner asked to grow the app to 200 MB *"with every function usable"*.
Size is a cost and not a feature, so this is read as a **budget**: the
owner will accept a much larger app if it buys real ability. Today's
release build is 56 MB. This step added none, and that is the point of
doing it first - the largest gain in "feels like an assistant" was free.

What size could buy next, researched 10 Nov 2026 (sources in the memory
graph, `dec-more-assistant`), **none of it built**:

| Ability | What it needs | Size |
|---|---|---|
| Talk to it, hear it answer | The phone's own speech recognition and voice | 0 MB, where the phone has them |
| Understand loose sentences as actions | A small on-device model trained for calling functions (FunctionGemma, 270M) | about 270 to 290 MB |
| Find by meaning, not by the exact word | An on-device embedding model (EmbeddingGemma) | under 200 MB of memory; file size not confirmed |
| Hindi and Hinglish speech without the phone's recogniser | A bundled speech model | 14 MB to several hundred; the small one gets about one word in four wrong by its author's own test |

The advice recorded for the owner: keep the install small and offer the
heavy pieces as **downloads the reader chooses on Wi-Fi**, as the phone's
own apps do. Google Play allows 200 MB in the base app and 1.5 GB in each
separate pack. Every function must still work without a pack.

## Options considered

| Option | Why not first |
|---|---|
| Send day questions to Horizon | A model would be asked to restate facts the core already has, at a cost per question, with a chance of getting them wrong, and not offline. The core decides; a model only words (`dec-core-decides-ai-words`) |
| Bundle a model to understand any sentence | 270 MB or more for what a few dozen phrasings cover on day one. It is the right *second* step: it parses what the rules miss, and the core still answers |
| Voice first | The answers have to exist before they can be spoken. This is what voice will read out |

## Consequences

- Ask's first line is now true.
- A read-aloud voice has sentences to read: every answer here is one or
  two short sentences by design.
- The phrasings are English. Hinglish forms (*"aaj kya hai"*) are not
  read yet.

## Not done, said plainly

- **Not on a device.**
- **English only**, and only the phrasings listed in `about.rs`'s tests. A
  question put another way falls through to the search, as before.
- **It answers; it does not yet act.** *"Move the gym to tomorrow"* and
  *"mark Physics attended"* are the next step: the same reader, proposing a
  change the reader confirms with a tap.
- **No voice.** Speech stays parked (`dec-speech-later`) until the owner
  says otherwise.
- A course is matched by any word of its name of three letters or more; two
  courses sharing a word (*Physics I*, *Physics II*) answer with the first.
- Sleep (*"how did I sleep?"*) is not answered.

## Revisit when

- Testers ask the day things it does not read: add the phrasing and a test,
  or - when the list of misses is long - add the small model as a pack to
  parse them.
- The owner unparks speech.

## Sources for the sizes (10 Nov 2026)

- Play's size limits: https://support.google.com/googleplay/android-developer/answer/9859372
- Size and installs, Google Play, 2017: https://medium.com/googleplaydev/shrinking-apks-growing-installs-5d3fcba23ce2
  (one later test that did not reproduce it: https://medium.com/@martinmazanec/shrinked-app-size-by-42mb-was-it-worth-it-ac34f76b14c7)
- FunctionGemma for actions on a phone: https://ai.google.dev/gemma/docs/mobile-actions
  (sizes from community model cards, not an official figure:
  https://huggingface.co/litert-community/functiongemma-270m-ft-mobile-actions)
- EmbeddingGemma: https://developers.googleblog.com/introducing-embeddinggemma/
- A small Hinglish speech model and its author's own test: https://huggingface.co/hitl-systems/lipi-hn
- Android's own recogniser on Hindi and English mixed: https://hackernoon.com/testing-androids-on-device-speech-recognition-with-hindi-english-code-switching
