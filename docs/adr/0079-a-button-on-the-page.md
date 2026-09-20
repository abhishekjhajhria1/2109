# ADR-0079: A button on the page, on by default, that never shows a count

- **Status:** Accepted — built: the control, both escapes, the switch that
  undoes them, 20 checks and six mutations. **Never seen in a browser**
- **Date:** 2026-09-20
- **Deciders:** the user — *"can a floating pill like thing also be introduced
  or added by extension for quick use like if a user dont want to use
  shortcuts"*
- **Builds on:** [ADR-0071](0071-nothing-is-hidden-the-ladder-only-volunteers.md)
  (nothing is held back), [ADR-0078](0078-the-ios-half-and-the-surface-nobody-opens.md)
  (what a surface nobody chose to open may say), ADR-0035 (escalation is of
  specificity, never of volume)

## Context

Every way into this product from a web page was invisible until you already
knew it was there:

| Way in | Visible? |
|---|---|
| `Alt`+`S`, `Alt`+`Shift`+`S`, `Alt`+`Shift`+`L` | No. Nothing ever says they exist |
| The context menu | Only after a right-click |
| The selection bubble | Only while text is selected |
| The toolbar icon | **Yes** — and it costs a click and a popup to reach a button that saves the page |

So the one discoverable door was also the slowest, and the fast doors were
secrets. That is the same defect the ladder screen fixed inside the popup
(ADR-0071), one level out: a feature nobody can find is indistinguishable from
a feature that is not there.

The counter-argument is real and is why this took an argument. **An extension
that injects a visible element into every page on the web is making a large
claim**, and the category is full of controls that are hated — the grammar
checkers, the coupon finders, the price trackers. Every one of them is hated
for the same two reasons: it cannot be dismissed, and it shows a number.

## Decision

### 1. One control, bottom-left, and one click saves

A small pill at the bottom of the page. At rest it is the product mark at 55%
opacity; on hover or focus the word arrives beside it and it says **Save this
page**. Pressing it saves. A `⋯` opens three rows: *Bring it back later*,
*Hide it on this site*, *Turn it off everywhere*.

**Not click-to-expand-then-click.** That would be one press *worse* than the
toolbar icon this exists to beat, which would make the whole thing pointless.

**Bottom-left, not bottom-right.** The toast lives bottom-right and so does
every third site's chat bubble. The thing you press and the thing that answers
must not share a corner, or pressing it makes it vanish under its own reply.

### 2. It never shows a count, and that is a hard rule

Not what is due. Not what is waiting. Not a badge. This element is in front of
the reader on **every page they open**, which makes it the same kind of surface
as the home screen widget (ADR-0078): a number there that can be fallen behind
on is a nag forty times a day rather than a fact.

The label is the whole of its state, and it has exactly two values — *Save this
page* and *Saved*. A test asserts no digit reaches any visible label.

### 3. On by default, because both escapes exist

Shipping it off by default would reproduce the exact problem it exists to fix.
On-by-default is only defensible with a way out, so there are two, and they are
different questions:

- **Hide it on this site** — for the handful of places where the corner is
  already busy, or where the reader simply does not save from.
- **Turn it off everywhere** — for a reader who does not want it at all.

Both live in the popup's *A button on the page* section, which is what makes
"off everywhere" not a one-way door. A reader who pressed it on a whim and then
could not find their way back would have lost the only visible entrance to the
product.

### 4. Where it is kept is not an op

**A fact about one browser on one machine, not about the reader.** The phone
has no page to put a button on, so the setting would mean nothing there; and
the op log is append-only and forever, so a log that filled with window
furniture would stop being a log anybody reads.

It lives in the worker's own storage, beside the phone's key and the
companion's *already spoke today* flag — the same argument `notToday` makes
about waving a row away for an afternoon.

### 5. It gets a shadow root, and the toast does not

The rest of `content.js` repeats `popup.css` by hand in inline styles, and the
file's own header explains why: a content script cannot trust the page's CSS.

That trade is right for something that lives 2.4 seconds and wrong here.
**Inline styles lose to `!important`**, and `button { font-size: 24px
!important }` is an ordinary rule on the web. A toast can afford to look wrong
somewhere for two seconds; a control that sits on every page for a whole visit
cannot. So this one is isolated where page CSS cannot reach it.

Open rather than closed: a closed root hides nothing from a page that can
already see the host element, and would hide it from a debugger and from the
harness for no gain.

### 6. One control at a time

The pill leaves while a selection is up. The bubble offers sending the passage
and the pill offers saving the page, inches apart, and a reader mid-selection
is deciding about the passage.

## Consequences

- **The first visible, one-press way to keep a page**, which is what the
  product is for and what it did not have.
- 20 new checks in `page.cjs` and `popup.cjs`. Six mutations, all caught —
  including one that only started failing after a fixture was fixed: a click on
  an already-saved pill sent nothing either way, because a mutated handler
  failed on the dynamic import before it could reach the worker.
- One extra round trip per page: none. `savedHere` already ran on every page to
  repaint highlights, and now answers both questions at once.
- **Never seen in a browser.** The shadow root, the blur, the hover expansion
  and the stacking against real sites are all unproven — `page.cjs` fakes
  `attachShadow` as a plain child and gives no isolation at all, which is
  honest about what it can check.

## Revisit when

- Somebody wants it draggable, or on the right. Both are reasonable and neither
  is worth the state until a real reader says the corner is wrong.
- Somebody wants a count on it. The answer is in §2 and it is no.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
