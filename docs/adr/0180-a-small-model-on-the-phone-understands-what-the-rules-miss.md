# ADR-0180: A small model on the phone understands what the rules miss

- **Status:** Accepted - 15 Nov 2026. Built the same day: the core's reader
  and the C boundary tested, Ask's path tested with literal answers, the
  model trained, converted and scored on held-out sentences in the phone's
  own runtime (below); the release APK builds with it (64.2 MB, every native
  library 16 KB aligned). **Not on a device, and not offered in any build
  yet**: the model file needs a home
  (`BRAIN_MODEL_URL`), which is the owner's to give.
- **Date:** 2026-11-15
- **Deciders:** the owner, with Claude. On 15 Nov 2026: *"let's make our app
  do things that we decided and that small llm thing we discussed...ask me
  questions"*. Asked what the model should do first, the owner chose
  *Understand loose sentences*; asked how it should arrive, *Optional
  download* (`dec-on-device-model`, decided). The step was advised on 10 Nov
  as step 4 of `dec-more-assistant` (ADR-0163's table).
- **Builds on:** ADR-0163 (Ask answers about the day), ADR-0165 (Ask acts on
  what is said, with a tap), ADR-0166 (moves), ADR-0168 and ADR-0171 (spends,
  water, meals), ADR-0116 (intentions), ADR-0072 (a model fetched once and
  checked by hash). **Refines** ADR-0004 (hosted models, not self-hosted): a
  model may run on the reader's own phone. **Supersedes** `q-model-choice`'s
  28 Oct answer that a downloaded model of our own was not chosen.
- **No schema change.** No new op: every offer is one the log already had.

## Context

Ask's rules read a few dozen ways of saying each thing - *"gym done"*, *"I
attended Physics"*, *"move the lab report to tomorrow at 6"*. Students say
them a hundred other ways, and half of them in Hinglish: *"finally wrapped up
that chem lab thing"*, *"aaj physics nahi gaya"*, *"kal shaam 6 baje mummy ko
call karna yaad dilana"*. The rules find nothing, and Ask searches the notes.

The owner set the bounds before this: the core decides every suggestion and a
model only parses what is said (`dec-core-decides-ai-words`); on-device by
default (`dec-ai-both`); 200 MB is a budget for real ability
(`dec-more-assistant`); students' phones are mid-range, and Gemini Nano
reaches only some flagships (`dec-ai-layers`).

## Options considered

| Option | Pro | Con |
|---|---|---|
| **FunctionGemma 270M, fine-tuned on Saekhi's own calls, on the phone** (chosen) | Built for one job: a sentence to a function call. ~288 MB int8, ~550 MB of memory while it runs, under a second on a recent phone (Google's model card). Every phone, offline, nothing leaves | A small model is wrong sometimes; needs training data and a host for the file |
| Gemini Nano (ML Kit Prompt API) | Free, already on the phone, no download | Pixel 9-10 and some flagships only - not the phones students carry; beta |
| Saekhi Horizon or the reader's own key | Strongest model | Every sentence leaves the phone, costs money, fails offline - for a job a small model does |
| Gemma 4 E2B on the phone | Far stronger, writes as well as reads | About 1.5 GB of memory at 4 bits, and a gigabyte or more to download - not for a mid-range phone, not for this job |
| More rules | Free, exact | Every new phrasing is a code change; Hinglish multiplies them |
| Bundle the model in the app | Works at once | Play caps the base app at 200 MB; the app is 40 MB and the model 288 |

## Decision

1. **The model names; the core decides.** FunctionGemma is trained to write
   one call from a short list - `task_done`, `task_drop`, `task_move`,
   `class_attended`, `class_missed`, `gym_done`, `gym_skipped`, `practised`,
   `spent`, `water`, `meal`, `remind`, `ask_day`, or `none` - with the words
   that name its subject. `crates/core/src/understood.rs` reads the call
   into the core's own terms; `Session::understood` looks up the task, course
   or skill **with the same code the rules use** (`Session::deed` was split
   so both share `offer`), and answers exactly what the rules would have
   answered. An unknown function, a missing argument, a number that is not
   one, or a name the log does not hold is nothing - never a guess.
2. **It proposes; the tap writes** (rule 4). Nothing is written by the model
   or by the core's reading of it. Ask shows the core's offer with its one
   button, and under it, plainly: *Read as "done with chem lab" by the model
   on this phone.*
3. **Asked only about what the rules missed.** A sentence that a job, a
   deed, a question about the day or an intention already answers never
   reaches the model. Ask says *Reading it another way, on this phone…* while
   it reads; a reading that names nothing leaves the rules' answer as it was.
4. **One prompt, owned by the core.** `brain_understood_prompt` builds the
   prompt the model was trained under, with any special token the reader
   typed taken out, so typed words cannot open a turn of their own. A core
   test reads `tools/understood/fmt.py` and fails if the two drift.
5. **An optional download, on Wi-Fi only.** About 290 MB, never in the app.
   *Settings > Your own AI > Understand more ways of saying things*, and once
   in Ask under a sentence nothing answered (*Not now* is final there).
   Android's download manager fetches it on an unmetered network, and the
   file is kept only if its SHA-256 is the one the build names
   (`BRAIN_MODEL_SHA256`) - as the voice model is (ADR-0072). *Remove* takes
   it away. Absent from a build that names no file.
6. **Run by Google's LiteRT-LM** (`litertlm-android` 0.19.1) behind
   `Understanding.kt`, our own channel, which hands back text and decides
   nothing: a raw-prompt session, greedy, on the CPU; the engine loaded at
   the first sentence and let go after 90 seconds of quiet.
7. **Trained on no reader's words.** `tools/understood/data.py` writes every
   training sentence from templates, slot lists and made-up names, in English
   and Hinglish; training on readers' words would need its own consent op and
   ADR. Every training and test line is checked against the core
   (`understood_check`): a call it reads, a time it turns into a day.

## How well it reads (measured 15 Nov 2026)

On sentences written by hand and never trained on. *Through the core* is
what a reader would be offered: the model's call read by
`understood::read`, with its checks, against the call the sentence means
(`crates/core/examples/understood_score.rs`). *Right call* is the function
alone.

| Set | Round one (2,934 sentences, 3 passes) | Round two (5,439 sentences, 2 passes) |
|---|---|---|
| `test3.jsonl`, 68 - **held out** from round two | - | **83.8% right through the core**, 94.1% right call; 1 refused; 2 false offers on 10 lines that wanted nothing |
| `test2.jsonl`, 70 | 65.7% usable, 91.4% right call | 80.0% right through the core, 94.3% right call; 7 refused; 2 false offers on 10 |
| `test.jsonl`, 144 - round two's development set | 72.2% usable, 85.4% right call | 92.4% usable, 98.6% right call |
| **The int8 `.litertlm` in LiteRT-LM** (the phone's runtime, its Linux build), `test3.jsonl` | - | **82.4% right through the core**, 94.1% right call; 2 false offers on 10; 68 sentences in 24 s on a 4-core Xeon (about 0.35 s each) |
| The same, `test2.jsonl` | - | 78.6% right through the core; 2 false offers on 10 |

The file: `understood.litertlm`, 284,131,328 bytes, SHA-256
`0985b49c608e9c965eeffaf8dcf1de5d973e86c5f5d7cbc2b0f9f9fa0b937bba`, from
`fg-saekhi-2` (round two). The runtime's text **keeps the special tokens**
(`<start_function_call>call:...`) and stops at `<end_function_call>`; the
core's reader takes it either way.

Round one spelled names it had seen instead of copying them (*"Calculs"*,
*"Sociochemistry"*), did not know many Hinglish verbs (*"bhar di"*,
*"chhutti"*), and offered something on 5 of 18 lines that wanted nothing.
Round two added far more names - many made up, so the model learns to copy
rather than recall - more Hinglish, and more sentences that want nothing.
**Phrasings from both test sets were copied into round two's templates by
mistake and taken out before it trained**; `data.py` now refuses to write
any test sentence, and `test3.jsonl` was written after round two's data was
frozen.

Of round two's held-out "wrong" answers, most would still give the right
offer in the app: *"lab coat"* for the task *Lab coat return*, *"batminton
booking"* for *Badminton booking* and *"new backpack"* for *backpack* are
found by the same lookup the rules use. **What the core now refuses**
(`understood::read`): a name the reader did not say, an amount they did not
type, and a session, meal or water with no word for it - round two had
offered *"Log breakfast as eaten?"* for *"mujhe gaana sunna hai"* (I want
to listen to music) and *"Log ₹70 on dood?"* for *"the dosa was 70"*. What
it cannot refuse: *"the history teacher was absent today"* read as *History*
missed - every word was said. That offer still needs a tap.

## Consequences

- Ask understands what the rules miss, in English and Hinglish, offline, on
  every phone that downloads the model.
- **The app grows by LiteRT-LM's native library** (about 23 MB per ABI
  uncompressed) whether or not the model is downloaded.
- **About 550 MB of memory while a sentence is read**, released after 90
  seconds. Untested on a 4 GB phone.
- **Every retraining is a new file and a new hash**, and needs a home that
  keeps old files until builds that name them are gone.
- The weights are Google's under the Gemma Terms of Use, which the hosted
  file must carry.

## Not done, said plainly

- **Not on a phone.** Speed and the special tokens' handling are measured
  with LiteRT-LM's Linux build (0.19.2; the phone has 0.19.1), on a server
  CPU; memory on a phone is Google's figure, not ours.
- **No home for the file.** Until the owner hosts it, no build offers it.
- Wording the core's sentences, summarising kept things and speech are not
  this model's job.

## Revisit when

- A phone run shows more than a second per sentence or memory pressure on a
  mid-range phone: a smaller context, or Gemini Nano where it exists.
- Readers' reports show a phrasing family it misses: more templates, then
  retrain.
- A reader asks for answers in their own words: that is a writing model, and
  a new ADR.

## Sources (15 Nov 2026)

- FunctionGemma model card (size, speed, memory on a Galaxy S25 Ultra):
  https://ai.google.dev/gemma/docs/functiongemma/model_card
- Fine-tuning FunctionGemma for mobile actions (58% to 85%):
  https://ai.google.dev/gemma/docs/mobile-actions
- LiteRT-LM on Android: https://ai.google.dev/edge/litert-lm/android
- Gemini Nano's reach (ML Kit GenAI): https://developers.google.com/ml-kit/genai

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
