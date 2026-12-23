---
status: accepted
---

# The waiver format: the decision record of mathc waive

## Context

ADR 0005 promised a decision record whose fields are shared with
mathc-waiver. The mathc contract is fixed and public:
`waive ID --by WHO --reason WHY --valid-for DAYS --recovery ACTION`,
DAYS positive — and two honesty rules: a waiver is never a pass by
itself, and it cannot cover a refuted claim. The ratchet's term
already carried owner, reason and expiry; the recovery action and
the relative valid-for form were missing.

## Decision

- The ratchet term gains **`recovery`** — a non-empty action that
  says how the debt leaves. `Ratchet.validate` now demands a valid
  owner, reason and recovery; the baseline wire schema carries
  `recovery` in every entry, required like the rest.
- **`ostov waive <baseline.json> --relation R --source S --target T
  --by WHO --reason WHY --valid-for DAYS --recovery ACTION
  [--now N]`** appends a decision to the baseline: the fact is
  {relation, source, target}, the term expires at `now + valid_for`
  (days on the caller's clock, `--now` overrides). The field names
  and the flag names mirror mathc waive.
- The honesty rules carry over with the layer translation: a waiver
  becomes an exemption only inside a gate run where the subject is a
  real violation — waiving a fact that is not currently a violation
  writes a record but passes nothing by itself; a duplicate waiver
  (the same violation twice) is an invocation error, as is a
  non-positive `valid-for`.

## Consequences

- The decision record of ADR 0005 is complete: owner, reason,
  interval and recovery — the same field set mathc waive writes,
  so a human decision lands in both tools with the same words.
- The baseline schema v1 gains the required `recovery` field before
  its first release; older ad-hoc files are dev fixtures, not
  artifacts.
- The lattice stays untouched: `exempt` still passes, but never
  silently — the report renders the owner, the reason and the
  recovery, and `verify-gate` still refutes any drift.
- The laws live in `test/ratchet_laws.ml` (term validation) and
  `test/format_laws.ml` (wire shape); the scenario waives a real
  yojson debt of the project and passes the gate on recorded
  decisions alone.
