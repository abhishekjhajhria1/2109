# ADR-0144: The product is called Saekhi, and its mark is a calligraphic S

- **Status:** Accepted - 28 Oct 2026
- **Date:** 2026-10-28
- **Deciders:** the owner, with Claude. The owner's words, 28 Oct 2026:
  - the name: *"Will name it saekhi"*, then *"No it's my nickname and it goes
    like say-khee"*;
  - the rename: *"yes"*, asked whether the app should say Saekhi now;
  - the mark: *"change the logo according to vibe of our app"*; of the first
    drawing, *"I didn't like that logo Give it a face or hidden structure maybe
    a cap or hat"*; of the faces in caps, *"None of these we need an minimal
    elegant logo that matches the future looks of our app"*; then, from four
    minimal marks, *A calligraphic S*.
- **Supersedes:** ADR-0105 (the name Nogging and the kabuto).
- **Amends:** ADR-0138 (the butler's default name was `Ward`).
- **Numbering:** 0119-0137 are held by the plan's steps.

## Context

On 28 Oct 2026 the owner widened what the app is for: a friend that runs a
college student's day and helps them grow smarter, calmer and wiser
(`dec-royal-education`, `dec-motto` in `docs/memory/graph.json`). The name
Nogging and its samurai helmet were chosen on 5 Oct for a study app.

Names were searched over three rounds: Japanese (Ryodo, Kyoyo, Niten),
Sanskrit and Arabic (Lilavati, Inaya, Kalavati and others), Greek (Arete).
Most short real words were taken; Ryodo's `.com` was too expensive for the
owner. The owner then chose their own nickname. **Saekhi is said "SAY-khee"
and is not derived from any word.** A meaning Claude first gave it, *sakhi*,
was the owner's correction to make, and nothing anywhere should repeat it.

What the registries said (GoDaddy, 28 Oct): `saekhi.com`, `.in`, `.app`,
`.ai` and `.co.in`, and `getsaekhi.com`, `asksaekhi.com` and `heysaekhi.com`,
were all free. A web search found nothing called Saekhi.

## Options considered

The mark, each drawn by `tools/make-logo.cjs`'s own geometry and shown at 16
to 192 px on light and dark:

| Option | Why not |
|---|---|
| An S with a small round friend beside it | The owner did not like it |
| A face in a graduation cap, the tassel an S (four versions) | "None of these": wanted minimal and elegant |
| A calligraphic S with a flat cap above it | Not chosen |
| A cap whose tassel is an S, solid or in line | Not chosen |
| Two half discs in ink and soft ink | Read as two shapes, not an S |
| Two rings and their overlap | Read as a card brand |
| **A calligraphic S** (chosen) | - |

The butler's default name:

| Option | Why |
|---|---|
| Keep `Ward` | Two names for one thing the reader talks to |
| **Saekhi, the product's name** (chosen) | "Ask Saekhi": one name for the app and its voice |

## Decision

**The product is Saekhi.** Everything a reader sees says it: the app's name
and labels on Android and iOS, *Keep in Saekhi* in the share sheet and the
selection menu, the widget, the Study mode rule in Android's Modes, the
extension's name and notifications, the party host's sign-in mail and pages,
the connector's tool descriptions and titles, the site, and the store drafts.

**The mark is a calligraphic S, ink on warm paper**: one stroke, thin at its
ends and full through its bowls, the way a broad nib lays an S down. `ink` and
`ground` come from `tokens.dart`'s calm look (ADR-0118), so the icon adds no
colour where colour means a learning temperature. `tools/make-logo.cjs` draws
it on every surface; below 24 px the thin ends are drawn heavier, or the S
breaks into two commas. The launcher's paper is `#FAF8F4`.

**The butler is called Saekhi until the reader renames it.**
`DEFAULT_NAME` in `crates/core/src/projection/butler.rs` is `Saekhi`. Until
now the settings sheet wrote `Ward` whenever the name field was left empty,
so **a `ButlerSet` naming exactly `Ward` is read as "no name chosen"** and
shows the default. The op is untouched (rule 1); the fold reads it. The sheet
now sends an empty name and lets the core answer.

**Identifiers do not change**, by the rule of ADR-0105:

- the Dart package and the Android application id `constellation` (the id is
  still to be chosen before the first upload: `q-app-id`);
- the Workers `11x`, `11x-connect`, `11x-party` and the D1 database;
- the deep-link scheme `elevenx`, the MCP server names `11x-studied` and
  `11x-notes`, and the Android log tags;
- **the sealing labels `11x/party/v1` and `11x/lend/v1`, which must never
  change**;
- the butler's code names: `WardView`, `WardSettings`, `brain.wardWith`,
  `crate::butler`. Readers see Saekhi; the code says Ward, as it says
  `constellation`.

Older ADRs keep saying Nogging, Ward and 11x; they are immutable, and those
were the names then.

## Consequences

- **The deployed hosts still say Nogging** until they are deployed again
  (`node party/stand-up.cjs`, `node connect/stand-up.cjs`); their stand-up
  scripts now wait for the word Saekhi.
- **A reader who really wanted their butler called Ward** sees Saekhi. Nobody
  could tell the two apart in the log, and the default was the likelier.
- **The domain is not bought.** `saekhi.com` and `saekhi.in` are the owner's
  to register; a trademark search (India and the US, classes 9 and 41) is
  worth doing before the site goes public.
- **The website prompt** (`docs/store/website-prompt.md`) says how to say the
  name and leaves whose nickname it is to the founder.

## Revisit when

- A registry or a trademark search finds a conflict.
- A store review objects to the name or the mark.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
