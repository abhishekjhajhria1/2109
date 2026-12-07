# The project's memory

A small graph of everything **decided, built, planned, asked and refused**, so
a session starts from one short answer instead of re-reading the plan, the
decisions and two thousand lines of docs, and so nothing the owner asked for
is forgotten between sessions. The owner asked for it on 20 Oct 2026:
*"make an nested or graph db so you don't waste any tokens whenever you start
working on project and also so you don't forget about features we have
talked about previously"*.

## Start every session with

```bash
node tools/memory.cjs brief          # ~80 lines: state, decisions not built, open questions, steps done
```

Then go only where the task needs:

```bash
node tools/memory.cjs find sign in   # every node mentioning both words
node tools/memory.cjs show dec-sign-in   # one node, the owner's words, every link both ways
node tools/memory.cjs list question open # by type, status or tag, combined
node tools/memory.cjs list step planned
```

The graph points at the long documents (`refs`); it does not replace them. An
ADR is still the record of a decision, and the plan is still the plan.

## The files

| File | Written by | What |
|---|---|---|
| `graph.json` | hand, in the same commit as the change it describes | features, decisions, the owner's words, open questions, signals, connectors, rules, people, and status overrides for generated nodes |
| `generated.json` | `node tools/memory.cjs sync` | one node per ADR (from `docs/adr/README.md`), per plan step (from `docs/plans/2026-10-19-the-plan.md`) and per ADR a step owes but nobody has written yet. **Never edit by hand.** |
| `research/*.md` | research passes | the long reports behind decisions, kept so nobody pays to research the same thing twice. `verify-*.md` is an adversarial check of the report of the same name: where they disagree, the check wins |

A node in `graph.json` with the id of a generated node **adds to it**: that is
how a plan step is marked built (`{"id": "m14", "status": "built"}`) without
editing the plan.

## A node

```json
{"id": "dec-sign-in", "type": "decision", "title": "...", "status": "decided",
 "summary": "one or two sentences", "said": [{"date": "2026-10-20", "words": "the owner's exact words"}],
 "refs": ["docs/adr/....md"], "tags": ["..."], "options": ["..."]}
```

- **id**: stable and readable. Prefixes: `area-`, `feat-`, `dec-`, `q-`,
  `sig-`, `con-`, `rule-`; generated ones are `adr-0117` and `m14`.
- **type**: `area`, `feature`, `decision`, `question`, `signal`, `connector`,
  `rule`, `person`, `adr`, `step`.
- **status**: `built`, `partial`, `planned`, `decided` (the owner chose it, not
  built), `open` (a question waiting on the owner), `researching`, `refused`,
  `superseded`, `live` (a rule or a person).
- **said**: the owner's words, **verbatim**, with the date. Paraphrase goes in
  `summary`, never here.

An edge is `[from, kind, to]`. Kinds in use: `about`, `part_of`, `records`
(a feature or decision and its ADR), `implements` (a feature and its plan
step), `after` (step order), `supersedes`, `refines`, `blocks` (a question and
what waits on it), `needs`, `conflicts_with`, `may_conflict_with`,
`must_keep`, `answers`, `decided_by`.

## Rules

1. **Change the graph in the same commit as the thing it describes.** A step
   built marks its node built; an owner's answer closes its question and adds
   or changes the decision, with their words in `said`.
2. **Run `node tools/memory.cjs sync` after adding an ADR or changing the
   plan, then `check`.** `check` fails on a dangling link, a `refs` path that
   does not exist, an unknown type or status, or a stale `generated.json`.
3. **Run `node tools/memory.cjs tidy` after editing `graph.json` by script.**
   It keeps one node and one edge per line, so a diff shows exactly what
   changed and a reader pays for one line per fact.
4. **Short.** A summary is one or two sentences; anything longer belongs in a
   doc the node `refs`.
5. **Keep the owner's status doc true** (`doc-where-we-stand`, since 7 Dec
   2026). "Where Saekhi stands" is a Claude Doc the owner reads to see what is
   built and what waits on them. Whenever something ships, a question is
   answered or the next step changes, update it through the docs connector in
   the same change, from this graph and the ledger, never from memory. Nothing
   in it is called tried on a phone unless the owner said so.
