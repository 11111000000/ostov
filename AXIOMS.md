# The executable model

This document fixes the actual contract of the current implementation.
The [philosophy](PHILOSOPHY.md) defines the meaning; here are the
computable rules and the CLI boundaries of Ostov.

## Types

- `Relation.t` — a closed set of five values: `imports`, `uses_symbol`,
  `implements_nominal`, `satisfies_structural`, `calls`.
- `Verdict.t` — `holds` | `refuted` reasons | `unknown` reasons |
  `exempt` reasons.
- `Facts.fact` — one typed edge: a relation, a source, a target.
- `Facts.manifest` — what an extractor sees: language, extractor,
  version, visible relations, named blindness.

## The laws of the verdict lattice

- Rank: `holds` < `exempt` < `unknown` < `refuted`.
- `join` is worst-wins: it takes the verdict of the higher rank and
  merges the reasons as a canonically ordered set (sorted, unique,
  stable).
- `join` is commutative and associative; `holds` is the identity;
  `refuted` absorbs every verdict.
- `passes` is true only for `holds` and `exempt`. `unknown` never
  passes — fail-closed.
- Carriers: `lib/relation.ml`, `lib/verdict.ml`; the laws live in
  `test/laws.ml`; their sensitivity is proven by the control
  `sed -i 's/| Refuted _ -> 3/| Refuted _ -> 1/' lib/verdict.ml`.

## The laws of capability manifests

- A manifest with an empty language, extractor or version is invalid.
- The relations a manifest lists carry no duplicates.
- A manifest accepts a fact only when the fact's relation is one the
  manifest lists.
- Carriers: `lib/facts.ml`; the laws live in `test/facts.ml`; their
  sensitivity is proven by a control that makes every relation visible.

## The shape of the repository

- Every module of `lib/` declares an `.mli` interface.
- The relation vocabulary is closed: five values, unique names.
- Carrier: `test/repository_lints.ml`; sensitivity is proven by the
  control `printf 'let broken = 0\n' > lib/without_interface.ml`.

## Planned contracts (not implemented)

- Exit codes compatible with math-coding: `0` holds, `1` refuted, `2`
  invocation error, `3` unknown, `5` broken tool.
- A verdict certificate: digests of the graph and the policy, a
  topological order, the list of edges; `ostov verify-cert` re-checks in
  O(edges).
- A decision record: owner, reason, validity interval.
- An extractor capability manifest format on disk.

## Observations

1. Merging reasons is a set: `refuted "a; b"` equals the result of any
   order of merging. That is a law, not an implementation detail.
2. Checking the repository shape is itself behavior: a module without
   an interface hides its invariants.
