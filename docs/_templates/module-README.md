# <module name>

> Copy this into every module. CI fails if a module has no README.
> Keep it under one screen. A long module README means the module does too much.

## Owns

The one thing this module is responsible for. If you need two sentences, the
module probably needs splitting.

## Does NOT own

**Fill this in properly.** Most confusion in a codebase is someone doing the
right thing in the wrong module. Name the neighbouring modules and what belongs
to them instead.

## Public surface

What other modules may call. Everything else is private, whatever the language
allows.

| Function / type | Purpose |
|---|---|
|  |  |

## Invariants

What must always be true inside this module, and the test that proves each.
Cross-reference `docs/invariants.md` for the global ones.

## Traps

Anything here that looks wrong and is not. Also add it to `docs/known-traps.md`
if a reader could hit it from outside this module.

## Tests

Where they live and how to run just these.

## Related

ADRs governing this module, and the modules directly upstream and downstream.
