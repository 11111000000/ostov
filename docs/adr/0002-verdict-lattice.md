---
status: accepted
---

# The verdict lattice and fail-closed

## Context

Every gate we studied has a bit for a verdict: pass/fail. easement honestly
prints its coverage gaps beside the verdict, but green does not depend on
them (`--require-evidence` is opt-in). Partiality lives in a side note, not
in the value of truth.

## Decision

`Verdict.t = holds | refuted reasons | unknown reasons | exempt reasons`.
The rank is worst-wins: `holds < exempt < unknown < refuted`; the reasons
merge as a canonically ordered set. `passes` is true only for `holds` and
`exempt`.

## Consequences

- Unknownness propagates compositionally: a rule over partial facts is
  `unknown`, never `pass`.
- `exempt` is a decision with an owner and a term, not the absence of a
  violation.
- The laws (commutativity, associativity, identity, absorption) are the
  tests of `test/laws.ml`; their sensitivity is proven by a control that
  breaks the rank of `refuted`.
