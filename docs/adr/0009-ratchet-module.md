---
status: accepted
---

# The ratchet as a module

## Context

A gate that fails on every legacy violation is unusable on a real
codebase; a gate that tolerates everything forever is not a gate. The
ratchet is the honest middle: known violations pass as recorded
decisions, new ones fail, and the baseline only ever shrinks.

## Decision

`lib/ratchet.ml` models the baseline as a list of entries: a
violating fact and a term — a non-empty owner, a non-empty reason and
an optional expiry on the caller's clock.

- `check ~now baseline violations` joins one verdict per violation: a
  violation inside the baseline with a valid term is `exempt` and
  names the owner and the reason; a violation outside the baseline,
  and one whose term has expired, is `refuted` and names the fact.
  The join is worst-wins, so one new violation refutes the whole run.
- `shrink baseline violations` keeps only the entries whose
  violations are still present, in canonical order (source, target,
  relation name). Fixing a debt removes it from the baseline
  automatically; the ratchet never adds an entry.
- `validate` demands valid terms and no duplicate violations.

## Consequences

- Expiry stays pure: the caller passes `now`; the module never reads
  a clock. When a term ends, the debt returns from allowed to
  violation — the record of the decision is not the decision's
  effect.
- An entry whose term expired but whose violation persists stays in
  the baseline: the record still explains the debt, while the verdict
  refutes it.
- The policy engine arrives later; when it does, the ratchet's
  subject becomes the policy's refuted facts.
- The laws live in `test/ratchet_laws.ml`; the sensitivity is proven
  by a control that turns a new violation into an exemption.
