# ADR-0105: The product is called Nogging, and its mark is a kabuto

- **Status:** **Superseded by ADR-0144** (28 Oct 2026: the product is Saekhi, its mark a calligraphic S). Was: Accepted — **built 5 Oct 2026**: every name a reader sees, on
  Android, iOS, the extension, the party host, the connector host and the
  site; the mark drawn by `tools/make-logo.cjs` onto all four icon surfaces.
  **The domain `nogg.ing` was free at the registry on 4 and 5 Oct and is not
  yet registered** - that is the owner's to buy
- **Date:** 2026-10-05
- **Deciders:** the owner (*"for name lets use nogging 42 / nogging 11 /
  nogging in some other form"*, 4 Oct; then *Nogging, at nogg.ing*; for the
  mark, *"something black and white with reference to zoro from one piece or
  to an samurai with 11x hidden somewhere in it"*, then *Kabuto alone*), with
  Claude
- **Replaces:** the name and seal of 21 Sep 2026 (`c0999f9`, *11x, as a seal
  pressed on paper*), recorded in `DECISIONS.md`

## Context

On 4 Oct 2026 the owner reopened the name: Japanese first, then Sanskrit,
Bagri or Marwari roots, numbers allowed, unclaimed, and a short domain that is
free. About 85 registry lookups found every short Japanese `.com` taken; a
shortlist (Dhi11, Abhyas11, Smarana, Kizamu) was not taken up. The owner then
named the root themselves: *nogging*.

The word reads two ways, and both fit. *Noggin* is the English slang for a
head - "use your noggin" - so *nogging* is using it. And a nogging is the
carpenter's word for the short brace nailed between two studs that keeps a
wall from buckling: what a study plan is to a week.

What the registries said (RDAP, 4 Oct): `nogging.com` is taken; `nogg.ing` -
the address that spells the name - is free, as are `nogging.app`,
`nogging.in`, `nogging.ai`, `nogging.dev` and `nogging.study`; with a number,
`nogging11` and `nogging42` are free in `.com` and `.app`. What a search
found: nothing called Nogging; *Noggin* was Paramount's preschool learning app
until 2 July 2024 (a Webby winner in 2023), and *Noggn* and *Noggin* are both
software companies - so an education app called Noggin-anything would sit
beside a large company's old education brand.

For the mark, the owner asked for black and white, a samurai or Zoro from
*One Piece*, and 11x hidden in it. **Zoro's own look - three swords with one
held in the mouth, the green bandana, the scar over the eye - belongs to Toei
Animation and Shueisha**, and an icon that copied it is what a store review
or a rights holder's takedown catches. A samurai is anybody's.

## Options considered

The name:

| Option | Pro | Con |
|---|---|---|
| **Nogging, at `nogg.ing`** (chosen) | The address is the name; one word to say and to search; nothing found using it | `.com` taken; people will type *noggin* |
| Nogging11, at `nogging11.com` | Keeps the 11 from 11x; a `.com` | A number to explain in every conversation |
| Nogging42 | The *Hitchhiker's Guide* answer to everything | The same, and the joke is not the product |
| Noggin42 / Noggin11 | The real spelling of the slang; `.com` free | Beside Paramount's old education brand |

The mark (each drawn by the real icon generator and shown at launcher,
toolbar, browser-tab and iPhone sizes on a page the owner chose from):

| Option | Why not |
|---|---|
| The hanko kept, with N, *nog* or NO/GG cut into it | The owner asked for black and white and a samurai instead |
| The old seal recut as four katanas spelling 1, 1, x | Read as kitchen knives |
| An ensō cut by a blade, signed with a small 11x seal | A line through a circle reads as ⊘, the "not allowed" sign |
| Three swords in a ring | Read as a trident at 48 px |
| A kabuto before crossed swords, black or white tile | The owner preferred the helmet alone |
| **A kabuto alone, ink on paper** (chosen) | - |

## Decision

**The product is Nogging, and its address is `nogg.ing`.** Everything a
reader sees says it: the app's name and labels on Android and iOS, *Keep in
Nogging* in the share sheet, the widget, the extension's name and its
notifications, the party host's sign-in mail and code page, the connector's
tool descriptions and titles, and the site.

**The mark is a kabuto, a samurai's helmet, in ink on paper** - `ink` and
`ground` from `tokens.dart`, so it adds no colour to a product where colour
means a learning temperature. 11x is hidden in it: **the two plates of the
crest are the 11, and the chin cords crossing under the helmet are the x.**
`tools/make-logo.cjs` draws it for every surface from signed distances, and
below 24 px draws a solid helmet with a heavier crest instead, because the
full drawing merges into one grey bar at 16 px.

**Identifiers do not change**, by the rule of 21 Sep:

- the Dart package and the Android application id `constellation` - a new id
  is a different app to the Play Store;
- the Workers `11x`, `11x-connect` and `11x-party`, and the D1 database
  `11x-party` - their addresses are compiled into builds;
- the deep-link scheme `elevenx`, the connector's MCP server names
  `11x-studied` and `11x-notes` (an AI app may already hold them), and the
  Android log tags;
- **the sealing labels `11x/party/v1` and `11x/lend/v1` in `crates/link`,
  which must never change.** Every sealed box and every lent copy is bound to
  its label, and a renamed label opens nothing sealed before it. `crates/`
  keeps 11x in its comments as well, so the compiled cores did not move.

Older ADRs keep saying 11x; they are immutable, and it was the name then.

## Consequences

- **Two names in the tree, deliberately.** A reader sees Nogging; the code
  says `constellation` and, in a few places, `11x`. A grep for either returns
  correct hits. Say Nogging in anything a reader sees, and leave identifiers
  alone.
- **The domain is not bought.** Until it is, the site and the hosts stay on
  `*.workers.dev`. Once `nogg.ing` is on the owner's Cloudflare account,
  sign-in mail can come from `hello@nogg.ing` with the domain authenticated,
  which ends ADR-0096's warning that mail from a Gmail sender lands in spam,
  and the hosts can move to `party.nogg.ing` and the like with one build.
- **ADR-0087 is still proposed**, and its seal pressed at a session's close
  was the 11x hanko. If it is built, it presses this mark, in ink.
- People will spell it *noggin*. Nothing is done about that yet.

## Revisit when

- `nogg.ing` turns out to be premium-priced or unavailable at registration.
- A trademark search in India or the US (classes 9 and 41) finds a conflict.
- A store review objects to the name or the mark.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
