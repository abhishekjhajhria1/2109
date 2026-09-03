# ADR-0031: A near miss is a suggestion for the bundle, never a match

- **Status:** Accepted
- **Date:** 2026-09-01
- **Deciders:** the user, asking whether a lightweight model could make concept
  matching semantic
- **Builds on:** [ADR-0026](0026-names-and-matching-live-in-the-core.md),
  [ADR-0027](0027-perception-at-the-edge-meaning-in-the-core.md)

## Context

`lexicon.rs` matches concept names by exact normalised phrase. The proposal on
the table was to replace that with an embedding table shipped in the content
bundle, so that *conditional probability* would find *Bayes' theorem* without an
exact name — deterministic at runtime, no network, and a real improvement to
voice capture, OCR and highlighting.

The module refuses it, in its own doc, with a reason:

> Not a stemmer, not a fuzzy matcher, not an embedding. Every rule here is a
> fold you could do on paper, because **a user watching concepts light up while
> they talk is being shown a claim about what they said**, and a claim that
> cannot be explained is a claim that cannot be trusted. A miss is recoverable —
> the text is still captured. A confident wrong match teaches somebody that the
> map guesses.

That reasoning is correct and this ADR does not overturn it. A star lighting
because two vectors were 0.81 apart is the map guessing, and the person watching
cannot tell a good guess from a bad one.

But the same doc names the fix for a miss:

> When a real phrase does not match, the fix is an alias in the content bundle,
> not a cleverer algorithm here.

**And nothing in the system ever found the missing aliases.** A star that does
not light has no pixels. A miss was discovered only when somebody happened to
notice an absence — which is the worst possible discovery mechanism for the fix
the module says is the right one.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Embeddings in the live matcher | Catches paraphrase, which nothing else will | Overturns a settled decision for the exact failure it was made to prevent: an unexplainable match, shown as a claim, in the one moment the product explains itself |
| Embeddings offline, materialised as aliases at build time | Live path stays exact | An author still has to review each one, so the expensive half is unchanged — and it would propose aliases for phrases no reader ever said |
| Leave it; write aliases by hand as they are noticed | No new code | "As they are noticed" is the part that does not happen. An absence has no pixels |
| **Report near misses from real usage, as suggestions** | Fixes the actual gap, from the actual text people wrote, with the live matcher untouched | Only catches what is nearly right. Genuine paraphrase still needs an author |

## Decision

**`Lexicon::near_misses` reports phrases that nearly named a concept.** It
produces no `Mention`, lights nothing, and writes no op. It is a separate return
type reached by a separate call, and a test asserts that the same text scans to
nothing while still yielding a suggestion.

Two rules, both applicable by hand:

1. **One word out of a multi-word name.** *greatest common factor* against
   *greatest common divisor*. The commonest real miss, because textbooks
   disagree about the last noun.
2. **One letter out of a word of eight characters or more.** *factorization*
   against *factorisation*. Material written for this audience carries both
   spellings constantly. Below eight characters one letter is most of the word,
   and *sum* against *sun* is a coincidence.

Nothing else. No stems, no vectors, no threshold anybody has to take on trust.
Every suggestion can be read next to the phrase it came from and be obviously
right or obviously wrong, which is the property that makes it safe to show a
person.

**Exactly one candidate *concept*, or nothing.** The distinction is
load-bearing rather than pedantic: the index holds several phrases per concept —
a title, an id leaf, every alias, and a number fold of each — so *greatest
common factor* comes within one word of both `greatest common divisor` and
`greatest common divisors`. Counting phrases makes one answer look like an
ambiguity and silently reports nothing. Counting concepts sees it for what it
is. A phrase genuinely a word away from two *different* concepts is not a
missing alias; it is a phrase too generic to be one.

## Consequences

**Makes easy:** a content bundle that improves from real usage. The escape hatch
the module always pointed at now has something pointing back at it.

**Makes hard:** nothing. The live matcher is byte-for-byte what it was, and
I-9 is unaffected — a test pins that two surfaces suggest the same aliases for
the same sentence.

**What it forecloses:** nothing, and that is deliberate. If semantic matching is
ever wanted, this ADR does not stand in the way of it — it only says that the
first attempt at the problem should be the cheap explainable one, and that the
expensive one should have to beat it.

**No consumer yet.** Nothing calls `near_misses`. The natural first one is the
voice capture surface, which is blocked on a platform channel, and an author
tool that nobody has asked for.

## Revisit when

- **Near misses stop being enough.** If real transcripts show readers naming
  concepts in words that share no tokens with the syllabus — genuine paraphrase
  — then the cheap rule has been beaten and an embedding is worth the ADR it
  would need.
- **The suggestion list gets long enough to be ignored.** A list nobody reads is
  the same as no list, and the fix would be ranking by how often a phrase was
  actually said, which needs a fold this does not have.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
