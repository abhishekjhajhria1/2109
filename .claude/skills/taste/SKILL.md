---
name: taste
description: The judgment layer for Constellation — how to tell work that is genuinely good from work that is merely busy, and how to make something feel expensive rather than decorated. Covers restraint, when depth and glass read as craft versus cheap, the honesty rule that every sentence be provable, and the specific moves this product refuses (streaks, ranks, badges, growth hacks). Use this whenever you are making an aesthetic or product judgment call — choosing between two designs, adding polish, deciding whether something is finished, reviewing your own work, or whenever a request uses words like cool, minimal, premium, clean, modern, or "make it nicer". Read it BEFORE writing UI code, not after.
---

# Taste

Most work that fails here does not fail by being wrong. It fails by being
**busy** — one more gradient, one more count, one more animation, each
defensible alone and ruinous together. This file is the argument for subtraction.

## The one question

> **What is this element claiming, and can the log prove it?**

Everything in this product is downstream of that. A number on a screen is a
claim about a person. A colour is a claim about how well they know something. A
sentence is a claim that will be read as true. If you cannot name the projection
that produces a thing, it is decoration wearing the costume of information, and
it should be deleted rather than justified.

This is not asceticism. It is what makes the app **believable**, and
believability is the whole product: a person who trusts the app when it says
"this is slipping" is a person the app can help. One unprovable flourish and
every honest sentence next to it gets discounted too.

## Restraint, concretely

The design book's best decisions are all removals. Learn from their shape:

| The tempting thing | What this product does | Why |
|---|---|---|
| An empty state for the party | **The block is absent** | "An empty party is a lonely screen that says so." An empty state advertises a hole |
| A streak | Nothing | It can be broken, and a broken streak is a reason to stop opening the app |
| A badge count on the icon | Refused on both platforms | Anxiety with no information in it |
| A leaderboard between friends | Refused | "The moment two numbers sit next to each other, one of them is losing" |
| A daily nag | One budgeted interruption, usually unspent | A product that only ever asks cannot be trusted about anything else |
| An invite code in the shared image | Refused | It turns the image into an ad |
| Filling an empty queue with busywork | **A screen that says go away, come back Saturday** | An app that will tell you to close it is an app you believe |

Read that last row twice. It is the highest-taste decision in the codebase and
it is *less* engaging on every metric a growth team would name. It buys the
credibility that every notification spends.

**When you are about to add something, find the thing it lets you remove.** If
nothing comes off, be suspicious — you are probably decorating.

## Making it feel expensive

Cheap and expensive are not about how much is on the screen. They are about
whether the screen is **consistent under scrutiny**. Four mechanisms do almost
all of the work:

**1. One of everything.** One curve (`cubic-bezier(.32,.72,0,1)`). One type
family per role. One accent meaning. A second curve is a second voice, and the
eye hears both. Whenever you find yourself picking a value, first check whether
this project already has one — `extension/src/popup.css`, and
`WHAT-WE-ARE-BUILDING.md` Part 10.

**2. Concentric radii.** `inner = outer − padding`, binding at insets of 8pt or
less. A 16pt panel with 12pt padding holds a 4pt inner radius, not another 16.
Nested corners that do not agree is the single most common tell of a build that
was assembled rather than designed, and almost nobody can name it — they just
feel that it is off.

**3. Optical alignment over metric alignment.** A pip is centred on the
*cap-height* of the label beside it, not on the line box. Text at 200% scale
still has to sit level. Measure it and test it; do not eyeball it once at
default size and move on.

**4. Depth that means hierarchy, never depth for its own sake.** See below.

## Glass, and how it goes wrong

Glass is right here — `GlassNav` already earns it — and it is also the fastest
way to make something look like a 2021 dribbble shot. The difference is whether
the blur is **doing a job**.

Glass is doing a job when:

- **Something is actually moving underneath it.** The navbar floats over
  scrolling content, so the blur tells you content continues below. That is
  information.
- **It marks a layer that outranks the content.** A sheet is above; the page
  behind it dims to 0.92. The glass is what says "this is temporary, the thing
  behind it is still there."
- **It stays legible.** Contrast is checked against the *worst* content that can
  scroll under it — a bright image, a dense star field — not against the average.

Glass is decoration when:

- It sits on a solid background with nothing behind it. Then it is a grey box
  with extra GPU cost, and on a low-end Android it is a grey box with a dropped
  frame.
- Every panel has it. If everything is glass, nothing is above anything, and you
  have spent the whole depth budget on texture.
- It carries a border gradient, an inner shadow, a highlight sweep and a noise
  layer. Each is defensible; together they are a sticker.

**The rule: at most two glass layers visible at once, and each must have
something behind it worth seeing.** `sky.glass` / `sky.glassEdge` exist; use
them rather than inventing a tint, so both themes stay honest.

## Coloured doors (ADR-0154)

Since 5 Nov 2026 a door - a place in the app - may wear a **hue tile**
(`design/hue.dart`): one colour per door, the same everywhere it is drawn,
always beside its name. Since ADR-0156 it is **ink on the app's well, no
colour at all** - saturated tiles read as "very cartoonish" (ADR-0155) and
the owner then asked for the calm, earlier look. The test is the one question above: a hue claims
only *which door this is*. The moment a hue changes with the reader's state
(redder as a deadline nears, warmer as a skill does) it is claiming a fact,
and that belongs to a temperature, a kind or a heat - with its own word.

## Minimal is not empty

"Minimal" is the most misused word in this brief. It does not mean fewer
features, more whitespace, or thin grey text on white. **It means every element
present is load-bearing, and the hierarchy is unmistakable in one glance.**

A screen is minimal when you can say, in one sentence, what it is for, and every
pixel is either that sentence or the way to act on it. Today's screen is
minimal, and it carries a star band, a headline, a census bar, three action rows
and a next-up list — because each answers a different question a person opens
the app with.

Failure modes that call themselves minimal:

- **Contrast starvation.** `inkFaint` for body copy. Legibility is not a style
  choice, and this app is read by tired people at 11pt on a bus.
- **Mystery meat.** An icon with no label because labels "clutter". The navbar
  has words on it deliberately.
- **Uniform weight.** Everything the same size and colour is not calm, it is
  unreadable. Hierarchy is what makes a busy screen feel quiet.
- **Deleting the thing that made it useful** to hit an aesthetic target.

## Interactive, without becoming a toy

Interaction earns its place when it **reveals something true that a static
drawing could not**. Dragging the map to see how concepts cluster is
interaction. A card that flips because flipping looks nice is a toy, and toys
get old on the fourth use — which, in a study app opened daily, is Thursday.

Test any proposed interaction against three questions:

1. **What does the person learn by doing it?** If the answer is "that the app
   can animate", cut it.
2. **Does it survive being done a hundred times?** Daily-use software is judged
   at repetition 100, not repetition 1. Delight that does not decay into
   *efficiency* becomes friction.
3. **Is it reachable with one thumb, and does it survive Reduce Motion?** Under
   Reduce Motion the rule is *keep the state change, drop the travel* — never
   "make it faster". If the interaction has no meaning left once the travel is
   gone, the travel was the whole thing.

## Sentences

The app's voice is a real asset and it is easy to wreck. Every string on every
screen arrives already worded from the core (I-9) — a screen that composes its
own copy has made a second source of truth. But when you *are* writing the
sentence in the core:

- **State the finding, not the encouragement.** "Four things you knew are
  starting to fade" beats "Keep up the great work!" — the first is information,
  the second is a mood.
- **Lead with what is about to be lost**, never with a countdown or a streak.
- **No exclamation marks. No emoji in product copy.**
- **Absence is said plainly.** "Nothing is due, and nothing is slipping" is a
  finished sentence. Do not hedge it into "You're all caught up — for now!"
- **Never describe the person beyond what the log proves.** The archetype line
  is absent in act one rather than hedged.

## Reviewing your own work

Before you call a screen done, do this pass — it catches more than a second
opinion usually does:

1. **Screenshot it at 85% and 200% text scale, in both themes.** Four images.
   Most defects are visible in one of them and invisible in the other three.
2. **Cover the colour.** Convert to greyscale mentally or actually. If the
   hierarchy collapses, colour was carrying meaning alone — which breaks I-35
   and fails for eight percent of men.
3. **Name every element's claim.** Anything you cannot source to a projection is
   a candidate for deletion.
4. **Count the ideas.** More than three per screen and the person will not find
   the one they came for.
5. **Ask what a person does next.** If a screen has no next action and is not
   deliberately terminal (the rest day is deliberately terminal), it is a
   dead end.

## The strongest signal that you are on the right track

You deleted something that took effort to build, and the screen got better.
That happened when the ladder screen became a receipt (ADR-0028) and when the
locked rows were removed. It will happen again. Do not defend work because it
cost something.

## Where the rules live

This skill is judgment. The specific numbers are elsewhere and they win over
your instinct:

- **`../../WHAT-WE-ARE-BUILDING.md` Part 10** — the design system: the palette
  with its hex values, the type rules, the full motion table, every measurement,
  and the haptics. This is the surviving record; `docs/phone.md`,
  `docs/prototypes/` and `app/lib/design/` were deleted on 2 Sep 2026 and are in
  `../../constellation-surfaces-removed-2026-09-02.zip`
- `extension/src/popup.css` — the palette as it actually ships, and the one
  meaning colour carries
- `docs/invariants.md` — I-35 (colour is never alone), I-38–40 (the party's rules)
- `docs/prototypes/design-book.html` — survived the deletion after all, and is
  still the canonical picture of every screen
- `motion`, `apple-feel`, `glass-and-depth` and `flutter-craft` were rewritten on
  2 Sep 2026; `mobile-ux` (flows, empty states, choosing paths, curation) and
  `mobile-engineering` (offline, content delivery, release, the platform floor)
  were added on 10 Sep 2026
