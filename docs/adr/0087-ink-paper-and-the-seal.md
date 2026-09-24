# ADR-0087: Ink, paper and the seal: every effect shows what just happened

- **Status:** Proposed. It stays proposed until the owner has *felt* these
  moments in an interactive prototype, not read them here. Four earlier visual
  passes on this app were rejected only once they were built and seen, and
  motion is the hardest thing of all to judge from a paragraph
- **Date:** 2026-09-23
- **Deciders:** the owner, with Claude
- **Builds on:** [ADR-0053](0053-one-voice-per-screen-and-colour-that-only-means-heat.md)
  (colour only means heat), [ADR-0054](0054-the-instrument-pass.md) (graphite,
  one filled object, every mark a number),
  [ADR-0058](0058-the-sky-is-the-path.md) (the sky is the path)

## Context

The owner asked for the app to be *"super cool, interactive, with tons of
visual effects, yet super elegant and minimal, as per people in Japan"*. On
this project a request like that is a specification, not a mood. Every part of
it is meant. So the job is to find the design where *tons of effects* and
*minimal* are both true, not to trade one for the other.

**They are compatible under one rule, which this product already lives by:** an
effect is allowed when it shows the reader something that just happened. Motion
bound to a cause reads as craft, however much of it there is. Motion with no
cause reads as noise, however little. Modern Japanese product design (Mercari,
note, SmartNews) and Korean (Toss) are restrained in exactly this way: quiet
screens that answer every touch precisely. The old idea that East Asian readers
want dense, busy screens describes the web of fifteen years ago.

**The real-world artefact already exists, and it is ours.** The 11x mark is a
hanko, a Japanese personal seal, carved 白文 (pale figure on red) and pressed on
paper (`tools/make-logo.cjs`). Its red is the `seen` temperature and its paper is
`ground`. A seal is pressed with ink into paper. So the materials of this pass
are not a new visual language. They are the three things the mark already
says: **paper, ink and the seal.** When a visual has failed here before, it
was because nobody named the real artefact (the Atlas was fog until it became a
survey map). This time the artefact is the name.

Korea shares all three: the 도장 (dojang) seal, 한지 (hanji) paper, and the
24 solar terms (절기). The pass is not Japan-only. It is East Asian craft
that happens to be this product's own mark.

What the app has today, so the pass builds on it rather than beside it:

- **No shaders at all.** Every effect is paint.
- **Haptics are five fixed calls** (`design/feel.dart`), one of them
  deliberately empty.
- **The duration table has thirteen moments** (`design/motion.dart`), one
  curve, and springs only under a finger.
- The sky drifts at 30 fps and stops under Reduce Motion and Low Power. Stars glow
  in the sky and never on paper (*"a glow on paper is a smudge"*).

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep the instrument pass as it is | Coherent and honest today | Does not answer the request. Almost every state change is a cross-fade, and the app is *still* where the owner wants it *alive* |
| A "futuristic" layer: neon, glow on everything, glass panels, particles | Reads as "effects" at first sight | Refused by `taste` and `mobile-ux` by name. It decays by the fourth use and spends the credibility the honest sentences need. Glass on content breaks the Liquid Glass rule |
| Japanese decoration: cherry blossoms, waves, wagara patterns, a seasonal skin | Reads as "Japanese" instantly | Costume. It claims nothing, and decoration imported from a culture reads as a tourist's idea of it, which Japanese readers are quickest to see |
| **Paper, ink and the seal, bound to events** (proposed) | Many effects, each showing a real change. Grounded in the product's own mark. Holds every existing rule | New shader and haptic work, and a prototype before any Dart, because none of it can be judged in writing |

## Decision

### The rule

**Every effect is attached to a moment the reader caused, and shows what that
moment changed.** Nine of the effects below re-draw a moment already in the
duration table. Only three are new moments. Nothing is ambient except the sky,
which already is.

**The ink is always a temperature.** Colour still means heat and nothing else
(ADR-0053). Where this pass uses coloured ink, it is the colour of a temperature
the moment actually produced.

### The materials

**Paper.** The light `ground` gains a fibre texture at or under 2% luminance,
like washi or hanji held at arm's length. It is rendered once per surface size
into an image and cached, so it costs nothing per frame. Its seed is fixed, so
every phone draws the same paper. Dark stays flat (ink stone is black). It
turns off under Increase Contrast and Reduce Transparency. **The test: nobody
can see it at arm's length, and everybody notices when it is removed.** If it
can be seen, it is too strong.

**Ink.** On paper (light theme), a mark whose temperature just changed
**blooms**: a disc grows from its centre with an irregular edge, then settles to
the plain disc. The edge is a function of the concept id's hash, the same
FNV-1a the sky uses for position, so a given concept blooms the same way on
every phone, forever. It is irregular, and never random. In the dark theme,
the existing glow does this job (light in the dark). One fragment shader,
`shaders/ink.frag`, precompiled by Impeller.

**The seal.** The 11x hanko is used inside the app at exactly one moment
(below).

### The moments that already exist, re-drawn

| # | Moment | Today | Becomes | Duration | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| 1 | Grade a card | Slides out | Can also be **thrown**: drag sideways, the card leans towards the grade it will give (hint in the direction of travel), and release projects the flick (right is Good, left is Again). The four buttons stay. The concept's neighbourhood ring blooms if its temperature moved | spring 0.8/0.3 | cross-fade | `graded` on the commit frame |
| 2 | Reveal the answer | *Show answer* | Unchanged, plus a tap anywhere on the card reveals, because the most-pressed control should be the easiest to hit | 180 | cross-fade | none |
| 3 | Session close | Moved stars ignite 90 ms apart | After the ignition, 間 (*ma*): **200 ms of stillness**, then **the seal is pressed**. It lands at 1.04× and settles to 1×, turned up to ±2° by the day's hash, while its ink spreads into the paper. **The seal's ink is the warmest temperature this session produced**: teal if something reached `mastered`, amber if `encoded`, graphite if nothing moved. The colour is still a claim. Only when the queue is finished, never on an early close | 200 + 260 | appears pressed | `queueDone`, on the contact frame, not before |
| 4 | Voice hold | Ring fills | An **ensō**, one brush circle, drawn while held. Its stroke width follows the microphone's input level, which is true information: *it hears you*. It closes on release | live | level shown, no sweep | `voice`, start and stop |
| 5 | Tap a place on the Atlas | Chain inked, rest dimmed | The chain **draws outward** from the tapped place: ink flowing down to foundations and up to what stands on it, staggered by graph distance, never more than 12 steps | ≤ 600 | appears at once | `star` |
| 6 | Census after a session | Bar re-flexes | The ticks that changed bloom, in the order they were reviewed, at the existing 90 ms ignite interval | 90 apart | appear | none |
| 7 | Push a sheet | Rises, page to 0.92 | **Materialises**: blur radius and scale rise with it (`glass-and-depth`), so it condenses out of the page rather than fading in | 300–400 | cross-fade | none |
| 8 | Today's headline | Appears | **Only when the sentence differs from the last one this reader saw**, it arrives phrase by phrase, 30 ms apart, never more than 12. The same sentence as yesterday does not move. Motion here means *this is new*, and nothing else | 30/phrase | appears | none |
| 9 | Switch destination | Cross-fade | **Unchanged.** The four are peers, and a slide would say one is inside another. Named here so nobody "improves" it | 140 | unchanged | none |

### The three new moments

**N1. Press and hold any concept to see what it stands on.** On a row, a star
or a stop, a hold of about 400 ms opens a **peek**: the concept's neighbourhood
blooms in place over the dimmed screen, with what it stands on below it and
what stands on it above, each at its temperature and with its word. Release
dismisses it. Sliding up opens the concept's sheet. It is the product's own
sentence, *this stands on that*, drawn without leaving the screen, and it
decays into efficiency: by the hundredth use it is the fastest way to answer
*why is this blocked?* The haptic is `star` when the peek opens, which is the
state change, not the touch-down.

**N2. Depth is temperature.** Today's sky sits in three planes: held stars
nearest, encoded in the middle, unlit farthest. It moves with scroll (1:1,
never animated) and with **device tilt**, up to ±6 pt, sampled at 30 Hz, on
Today only. Depth then carries temperature alongside colour, which **helps**
I-35 rather than decorating around it. The navbar, the one glass surface on the
screen, gets a specular rim that moves with the same tilt, which is how Liquid
Glass behaves on iOS 26. All of it stops off-screen, under Low Power and under
Reduce Motion, and the rim also stops under Reduce Transparency.

**N3. The season is in the date.** Today's date label carries the current
**solar term**, one of the 24 shared by the Japanese, Korean and Chinese
calendars: *THU 10 SEP · WHITE DEW* (白露, 백로). It is a true fact about the date,
not an ornament. It comes from the published table (Japan's National
Astronomical Observatory issues the dates each year), shipped as content, and
**never from an approximation**: a label that is a day wrong on a boundary is a
false sentence. The core answers it so the browser agrees. It uses English names
until ADR-0086's catalogue supplies 白露 and 백로.

### One more mark, because the log can prove it

**The mend.** A concept that was `Cooling` and is held again gets a hairline
seam across its large ring on the concept sheet, with the words *Recovered
once* in its subline (I-35: the word travels with the mark). This is 金継ぎ
(*kintsugi*): the break shown, not hidden, because a concept brought back from
forgetting is held more durably than one never lost. It is the best news the
forgetting curve has. The seam is drawn in ink, not gold, because gold would be a
colour with no temperature. It needs one field from the core, derived from the
log. No op.

### Haptics and sound

- **The seal press gets a composed haptic**: a sharp transient and a short
  decaying tail (iOS Core Haptics; Android `VibrationEffect.Composition` with
  `PRIMITIVE_THUD` where the device has it, `mediumImpact` where it does not).
  It is one new method on `Feel` and one platform channel. The three rules hold:
  on the state change, never on touch-down or scroll, never for something the
  reader did not cause.
- **Sound: off by default**, one switch in You. Paper for a grade and wood for
  the seal, on the same frame as the haptic, silent when the phone is silenced.

### What stays refused

No particles, confetti or fireworks. No neon or glow on paper. No glass beyond
the navbar and sheets. No animated gradients. No number that counts up (a count
may cross-fade and never roll). Nothing on a rest day: the screen that says
nothing is due stays still. And no decoration that stands for Japan rather than
coming from what the mark already is.

### Budgets and accessibility

- 8.3 ms per frame at 120 Hz, **measured in profile mode on a mid-range
  Samsung**, not the emulator. Shaders are precompiled. There is one
  `RepaintBoundary` per animating mark and no new `BackdropFilter`.
- Every moment above has its Reduce Motion form written beside it. Reduce
  Transparency and Increase Contrast each switch off the paper and the rim.
  Low Power stops the tilt and the sky.
- 200% text on the 360 pt phone, both themes, in the camera.
- The duration table in `design/motion.dart` and in Part 10 gains exactly
  these rows: ink bloom 320, *ma* 200, seal 260, chain ≤ 600, phrase 30, peek
  240. Nothing animates that is not in it.

### How it gets built

1. **An interactive prototype first**, in `docs/prototypes/`, of moments 1, 3
   and 4, N1, N2 and the paper, running on a phone browser, so they can be felt
   and not described. This ADR is accepted, amended or superseded on what the
   owner says about that. **Built 23 Sep 2026: `docs/prototypes/ink-paper-seal.html`**
   - every moment above except the sound's final timbre and the composed
   haptic, which a browser cannot play; the ensō's level is simulated because a
   page cannot open the microphone, and says so.
2. Then screen by screen: Review (1, 2, 3), Today (6, 8, N2, N3), Atlas (5),
   everywhere (N1, 7), capture (4). Each is checked by the camera and **on a
   device**, because none of this is visible in a golden.

## Consequences

**Easy:** the app gains its most striking moments (the seal, the ensō, the
bloom, the peek) without gaining a single claim the log cannot prove. And the
visual identity becomes one thing from the icon to the last frame of a session:
a seal pressed on paper.

**Hard:**

- **The first shaders in the app**, with Impeller behaviour to verify on
  Android and iOS both. A throw-to-grade gesture must never fight the scroll
  or the system back gesture.
- A composed haptic per platform, and devices that cannot play it.
- **The risk this ADR exists to name: effects that do not decay into
  efficiency.** Each one must pass the hundredth-use test on a device, and the
  one that fails it is removed, however good it looked on the first.
- The camera cannot see motion. Only the device can.

**What it forecloses:** a decorative "Japanese theme" or seasonal skin, and any
effect not bound to an event.

## Revisit when

- The owner rejects the prototype. Then this is superseded before any Dart is
  written, which is what the prototype is for.
- A mid-range Samsung misses the frame budget on any moment. That moment
  simplifies until it fits, or goes.
- In testing, a reader cannot say what an effect showed them. Then it is
  decoration and comes out.
- ADR-0086 lands Japanese or Korean type. Vertical text (縦書き) for a single
  line at session close then becomes possible and worth a look. It is not
  proposed here, because it needs the fonts first.
