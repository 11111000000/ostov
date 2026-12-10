---
status: accepted
---

# The negative-control engine as a module

## Context

Math-coding proves a verifier's sensitivity with a protocol: the subject
passes, a copy takes a control change, the subject digest moves, the same
verifier fails. easement has nothing like it — its rules ship with no
proof they can fire. The protocol deserves to be a reusable module, not
a story about an external tool.

## Decision

`lib/control.ml` implements the protocol over any checker of fact lists:
`prove checker subject violation` returns `Invalid_subject` (the subject
was not green), `Subject_unchanged` (the violation was already there),
`Not_sensitive` (the checker still passes after the change) or `Proven`
(the checker stopped passing). `synthesize manifest` derives a minimal
violation from what the manifest cannot see.

## Consequences

- The engine is pure: no copies, no digests, no I/O — the protocol's
  essence (initial pass, change, refusal) fits a function.
- A subject that already carries the violation is only green to a
  checker that ignores it: `Invalid_subject` and `Subject_unchanged`
  are different honest stops, and both are law-tested.
- When the policy engine arrives, its rules will be checkers of this
  shape, and `ostov control --rule X` becomes a CLI over `synthesize`.
