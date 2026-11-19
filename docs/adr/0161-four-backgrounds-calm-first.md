# ADR-0161: Four backgrounds, and Calm first

- **Status:** Accepted - 10 Nov 2026. Built the same day; photographed by
  the camera in all four; **not yet on a device**. Supersedes in part
  ADR-0159 (the moving light as the app's ground for everyone, and the
  *Moving light* switch).
- **Date:** 2026-11-10
- **Deciders:** the owner, with Claude. Their words, 10 Nov 2026, of a
  frame of You that had been photographed with no light behind it: *"Loved
  this theme in this ss"*; then *"can we have option so user can switch
  between this and older theme if wanted"*; then *"Let user have all the
  choices about theme ...tbh I like it without moving lights behind maybe
  the lights moving behind can be made cool and awesome and more minimal
  and pleasing"*.
- **Builds on:** ADR-0098 (Dusk), ADR-0159 (frost over moving light)

## Context

ADR-0159 put drifting orbs of colour behind every screen. The camera
photographs most destinations standing alone, on flat ground, and the owner
judged the look from one of those frames - which is calmer than what the
app drew. Shown the two side by side, they preferred the calm one, and
asked that the choice be the reader's.

## Decision

**Settings › Look and voice › Background**, four choices
(`Backdrop` in `shell/prefs.dart`):

| Choice | What it is |
|---|---|
| **Calm** (the default) | Frost panes on a quiet, flat ground. No light, nothing painted per frame |
| **Soft light** | A faint wash of colour behind the frost, holding still |
| **Moving light** | The same wash, drifting on a 64-second turn; still under Reduce Motion and while covered |
| **Paper** | The earlier look's surfaces: solid cards with a hairline, no glass, no light |

- **The light is quieter.** Each orb is let through at 42% of its colour
  (`lightStrength`): a tint behind the page, never shapes behind the words.
- **Everyone starts on Calm.** The old `moving` switch is not read.
- A pref, not an op: how the app looks is not a fact about the reader.
- The theme (Automatic, Light, Dusk, Dark) is a separate choice, as before,
  so every background comes in every theme.

## Not done, said plainly

- **Paper is the earlier look's surfaces, not its typefaces.** The earlier
  look set headlines in Fraunces and text in IBM Plex Sans. Every text style
  in the app is a compile-time constant naming its family, so switching
  families at runtime means rewriting how all of them are defined. Not done
  here; it is its own piece of work if the owner wants it.
- The owner also asked for the home-screen widgets to be improved "like
  these"; the pictures did not arrive in the session. Asked for again.
- Not seen on a phone.
