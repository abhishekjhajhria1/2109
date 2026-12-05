# Day one

Everything a reader can do on the day they install this, every door into the
product, and the short list of things that genuinely cannot be true yet.

This exists because "progressive disclosure" and "a feature nobody can find"
look identical from outside, and the only difference is whether the product
will tell you. So this is the list, and everything on it is reachable on the
first day by somebody who wants it.

---

## The rule

> **Nothing is held back as a reward.**

The disclosure ladder (ADR-0071) decides what to **volunteer**, and gates
nothing. Every rung can be switched on immediately from one row:

| Surface | Where |
|---|---|
| Phone | **You → What arrived → Turn everything on** |
| Browser | **Popup → Tune this → What arrived → Turn everything on** |

The browser half did not exist until 20 Sep 2026, which mattered more than it
sounds: the extension is the half most people install first, so for them the
ladder *was* a gate, with no visible list and no way out.

Either switch writes one `FeatureEnabled` op per feature rather than one
meaning "all", so a reader who does this on day one and asks in a year why the
map was already there finds the row saying they turned it on themselves.

---

## Every door in

### The browser

| Way in | Does |
|---|---|
| `Alt`+`S` | Saves this page |
| `Alt`+`Shift`+`S` | Sends the selection |
| `Alt`+`Shift`+`L` | Brings this page back later |
| Right-click a page | Save this page · Remind me about this… |
| Right-click a selection | Send selection to brain · Remind me about this… |
| Right-click a **link** | Keep this link for later — filed from the address alone, without opening it |
| Right-click a **video** | Watch later — keeps the page, not the stream |
| **A button on the page** | Bottom-left, on every page, on by default. One press saves what you are reading; `...` offers *later*, *hide on this site* and *off everywhere*. It never shows a count |
| Select any text | A bubble: send it, or mark it **Important · Confusing · Already know** |
| After any save | **Later**, offering three instants that each say the time they set |
| The toolbar icon | Today · Map · Library, the review session, a concept's workings, and everything above |
| A companion notice | Opens what is waiting, or what is fading |

### The phone

| Way in | Does |
|---|---|
| The app icon | Opens where you were |
| **Long-press** the icon | Say it · Record the room · Write it |
| Quick Settings tile *(Android)* | Capture — reachable over the lock screen, and it never starts the microphone |
| Control Centre *(iOS 18)* | The same control. iOS has **no API to offer one**, so the reader adds it themselves and the app draws no offer |
| Home screen widget | Today's sentence, the size of the work, and the three keys |
| **Sky** widget | The reader's own sky, lit where they have learned, rings where they have not; tap it and the Atlas opens. No number on it, ever |
| **Say it** widget | One key, straight into speaking - the home screen and, on iOS, the Lock Screen |
| Lock Screen widget *(iOS)* | The same sentence, one line |
| Share a screenshot into it | **Keep in Saekhi** sits in the share sheet's first row on Android, the way a chat does (ADR-0083); on iOS it is the *Keep in Saekhi* extension, once its target exists (`runbooks/run-on-ios.md` §6). Reads the text on the device and matches it against the syllabus |
| The capture key | Thumb height, on every screen, in the app itself |

### Across devices

Six digits, once, and no server: one device shows a code and the other types
it (ADR-0069, ADR-0190). The code is an address, so it changes on a new
network. Two of your own phones, or a phone and a tablet, keep their pairing
and only retype the code; they become one record and catch up when you tap.
The browser has no way to retype it yet, so on a new network it forgets the
phone and compares six digits again. Everything saved in the browser crosses
when both are open on the same wifi.

---

## What genuinely cannot be true on day one

Three things, and all three are **evidence gates** (I-29) rather than locks.
Each returns nothing until there is enough, and the app says so with a number
rather than a shrug.

| | Needs | Until then |
|---|---|---|
| Your own forgetting curve | 120 review outcomes | The curve that fits people in general |
| The **rest** of your model — the other twenty weights | 400 reviews across **40 cards** | The same |
| The four calibrations — session length, leech threshold, difficulty prior, weekly intake | Their own floors | Population defaults |

Two things worth knowing about the second row.

**It counts cards as well as reviews, and that is not pedantry.** A review
chain stops at its cap — the head of it, because the early repetitions are
where the weights are identifiable — so somebody grinding thirty cards can
answer them for a year and never arrive. The screen says *"it needs variety
more than repetition now"* rather than a number that will never be reached.

**A fit that is not better is not kept.** It has to beat the population default
by 1% on chains it never trained on. A schedule change cannot be undone — you
cannot un-forget somebody's cards — so the worst case of fitting is that
nothing happens (I-25).

None of this is a feature being withheld. It is the product refusing to claim
it knows you before it does, which is the thing it is for.

---

## What is not ready yet, and is not a gate either

Plain about the difference: these are unbuilt, not withheld.

- **Sync across networks.** Devices exchange only on the same wifi. Everything
  else waits on the relay-and-identity decision (ADR-0077).
- **Guardians and groups.** The payload is built and has nowhere to go.
- **iOS on a real iPhone.** The app has compiled and run in the Simulator since
  13 Sep 2026; the widget and the *Keep in Saekhi* extension are sources waiting to
  become targets, and nothing has been signed for a device - see
  `runbooks/run-on-ios.md`.
- **Languages.** English only. Japanese needs a real segmenter before concept
  matching works at all, and the core has three tests saying so.

---

## Related

ADR-0071 (the ladder volunteers and never gates), ADR-0076 (capture from
outside the app), ADR-0078 (the iOS half and the widget), ADR-0017 and
ADR-0029 (what has to be earned before it is claimed).
