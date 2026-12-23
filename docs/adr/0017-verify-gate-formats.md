---
status: accepted
---

# verify-gate and the formats over real runs

## Context

The closing step issued verdict certificates but nothing re-checks
them against real files, and the gate always printed json — the
renderers of ADR 0014 had no CLI binding. Both gaps are pure
wiring over existing modules.

## Decision

- `ostov verify-gate <certificate.json> <policy.json>
  <dune-file>...` re-checks a verdict certificate in one linear
  pass: it decodes the certificate strictly, rebuilds the graph from
  the current dune files, recomputes the policy digest, and holds
  only when digest, policy digest, edges and order all agree. It
  prints the JSON report with the graph digest as the subject and
  exits by the verdict: `0` holds, `1` refuted, `2` invocation
  error.
- `ostov check <policy.json> <dune-file>... [--format F]` renders
  through the report of ADR 0014: `text`, `json` and `sarif` render
  the verdict over the checked files; `mermaid` and `d2` render the
  graph of the run. `json` stays the default; an unknown format or a
  missing value exits `2`.

## Consequences

- The certificate loop closes: `certify` issues over real files,
  `verify-gate` re-checks them later — the re-verification of
  ADR 0003 works from the command line, linear in nodes and edges.
- The formats borrow ADR 0014's renderers; the gate has no renderer
  of its own, and `mermaid`/`d2` render the graph — a diagram of the
  subject, not a decorated verdict.
- The strict codec of the verdict certificate gains its laws:
  round-trip, unknown fields, wrong versions and wrong shapes are
  rejected by name.
- The scenario certifies the project's own dune files, re-checks
  them, tampers one file and shows `verify-gate` refute.
