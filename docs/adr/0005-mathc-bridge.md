---
status: accepted
---

# The mathc bridge

## Context

Ostov is a verifier; math-coding is a methodology over verifiers. The
division of labor must be contractual, not conventional: the method needs
an executor with compatible exit codes, an evidence format, and
auto-generated controls.

## Decision

- Exit codes: `0` holds, `1` refuted, `2` invocation error, `3` unknown,
  `5` broken tool — the mathc contract.
- Ostov's own architectural claims are claims in `spec.json` with
  verifiers and negative controls (see AXIOMS.md).
- The decision record format (owner, reason, interval) is shared with the
  mathc waiver.

## Consequences

- `mathc add arch ... --requirement "verifier:ostov check"` works without
  an adapter.
- The project dogfoods the method from the first commit: claims, each
  with a proven control.
- Ostov stands on its own without mathc — it is an ordinary gate for any
  CI.
