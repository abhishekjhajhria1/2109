# ADR-0150: Ask takes the Atlas's place in the bar, and the Atlas opens from Path

- **Status:** Accepted - 5 Nov 2026. Built the same day: the Ask destination
  (`app/lib/screens/chat.dart`), the Atlas as a room (`showRoom(fill: true)`)
  opened from a button on Path and from every door that used to switch to it.
  Supersedes the bar's list in [ADR-0117](0117-you-holds-the-desk.md) (the bar
  stays at four). Not yet on a device.
- **Date:** 2026-11-05
- **Deciders:** the owner (*"keep the chat window / option wherever it should
  be and one in place of atlas and move atlas as an button in path"*,
  5 Nov 2026), with Claude
- **Builds on:** ADR-0129 (asking what you kept), ADR-0116 (words read as
  something to do), ADR-0143 (the reader's AI may word an answer),
  ADR-0139 (the room), ADR-0140 (the Atlas opens on a list)

## Context

Saekhi had places to ask - the Desk's search box on You, *Say it*, a
concept's AI row - and no conversation a reader could find from the bar. The
owner wants one, in the Atlas's place, and the Atlas behind a button on Path.
`dec-today-butler` already promised "a box to ask"; `dec-core-decides-ai-words`
says the core decides and a model only words; the owner's AI direction
(5 Nov) is the core first, then the phone's own Gemini Nano, then a rented
model.

## Options considered

| Option | For | Against |
|---|---|---|
| A fifth tab | Keeps the Atlas in the bar | Five peers crowd a phone's bar at 200%; ADR-0117 held it at four on purpose |
| Ask as a sheet from a button on Today | No bar change | Not where the owner asked for it; a sheet is gone when it is pulled down, a conversation should stay |
| **Ask in the Atlas's place; the Atlas a room opened from Path** | Where the owner asked; a destination keeps its state while hidden, so the conversation stays; Path and the Atlas answer the same question (how far along am I) | The Atlas is a tap further away; its old doors (Today's sky, You's portrait, the Sky widget, rows aiming at a concept) must open the room instead |
| A chat answered by a model | Feels like other AI apps | Every word through a model, on a model Saekhi has not chosen yet (`q-horizon-model`); against the core deciding |

## Decision

1. **The bar is Today, Path, Ask, You.** Ask's mark is a word bubble with a
   point in it (`Glyphs.ask`).
2. **Ask is answered by the core, on the phone**, from answers it already
   gives elsewhere, in one place: something to do is offered for the list and
   written only on *Add* (`intentionRead`, `addIntention`); a question is
   answered from what was kept, cited, with *Word this with your AI* when the
   reader allowed it (the Desk's `KeptAnswer`, now shared); words naming a
   concept open it, where its AI row explains it another way; anything else is
   searched (the Desk's `FoundList`); and when nothing on the phone answers,
   it says so in one line. The screen decides nothing; it shows what the core
   returned and leaves out what it did not.
3. **The conversation is not kept.** It lives while the app does. What was
   asked is not a fact about what the reader knows, and keeping it would need
   its own op and its own consent. What *Add* puts on the list is kept, as any
   task.
4. **The Atlas is a room** (`showRoom(fill: true)`): the back arrow, the
   Atlas's own title and the rest of the height, the core's live view, and no
   edge swipe, because a swipe from the edge of a map is a pan. Path has an
   *Open the Atlas* button under its title; Today's sky and rows, You's
   portrait and the Sky widget open the same room. A row that aims at a
   concept still flies to it: the map reads the target when it mounts.

## Consequences

- The Atlas is no longer kept alive while hidden: its zoom and selection
  reset each time it opens. Its list opens first, as ADR-0140 decided.
- Which model answers inside Ask, when one does, follows the owner's answer to
  `q-horizon-model` and plan step M34 (Gemini Nano) without changing this
  screen.
- A question typed and not sent is lost if Android kills the app (the Desk's
  search box has the same gap). Small, and noted rather than fixed here.
- Tests: `app/test/chat_test.dart` (5: the bar's order, the tries, a task only
  on *Add*, a concept and an unanswered line, Path's button), the shell test,
  and the camera's new `chat` and `chat-asked` frames with Path's frames
  showing the button. Not yet on a device: the keyboard over the box, system
  back out of the Atlas room, TalkBack.

## Revisit when

- Readers ask Ask things the core cannot answer often enough that a model
  should word a general answer (then a brief the core builds, ADR-0030).
- The Atlas is missed in the bar.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
