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

- Every module of `lib/`, recursively including its subdirectories,
  declares an `.mli` interface.
- The relation vocabulary is closed: five values, unique names.
- Carrier: `test/repository_lints.ml`; sensitivity is proven by the
  control that adds `lib/format/without_interface.ml` and registers it
  in `lib/format/dune`: the subject must fail in a subdirectory, not
  only at the top level.

## The laws of certificates

- `Cert.of_facts` digests the canonically ordered fact multiset: sorted
  by source, then target, then relation name; each fact one line,
  fields joined with unit separators; SHA-256, 64 hex characters;
  `fact_count` counts the multiset.
- The digest is order-independent; duplicates change the digest and
  the count.
- `Cert.verify certificate facts` holds only when digest and count
  both agree.
- Carriers: `lib/cert.ml`; the laws live in `test/cert_laws.ml`; their
  sensitivity is proven by a control that removes the canonical sort.

## The laws of the negative-control engine

- `Control.prove checker subject violation` returns `Invalid_subject`
  (the subject was not green), `Subject_unchanged` (the violation was
  already present), `Not_sensitive` (the checker still passes) or
  `Proven` (the checker stopped passing).
- A subject that already carries the violation is green only to a
  checker that ignores it: `Invalid_subject` and `Subject_unchanged`
  are different honest stops.
- `Control.synthesize manifest` derives a violation from a relation
  the manifest omits; a manifest of all five relations yields `None`.
- Carriers: `lib/control.ml`; the laws live in `test/control_laws.ml`;
  their sensitivity is proven by a control that turns `Proven` into
  `Not_sensitive`.

## The laws of the format codecs

- A fact encodes with exactly `schema_version` (1), `relation`,
  `source`, `target`; a manifest with exactly `schema_version` (1),
  `language`, `extractor`, `version`, `relations`, `blindness`.
- Decoding is strict: a missing field, an unknown extra field, a wrong
  type, a wrong version, an unknown relation name and a duplicated
  relation are errors that name the field.
- Encoding is deterministic.
- The codec checks the shape; `Facts.validate_manifest` checks the
  semantics: layering, not duplication.
- Carriers: `lib/format/codec.ml`; the laws live in
  `test/format_laws.ml`; their sensitivity is proven by a control that
  accepts unknown fields.

## Planned contracts (not implemented)

- Exit codes compatible with math-coding: `0` holds, `1` refuted, `2`
  invocation error, `3` unknown, `5` broken tool.
- A verdict certificate: digests of the graph and the policy, a
  topological order, the list of edges; `ostov verify-cert` re-checks in
  O(edges).
- A decision record: owner, reason, validity interval.

## Observations

1. Merging reasons is a set: `refuted "a; b"` equals the result of any
   order of merging. That is a law, not an implementation detail.
2. Checking the repository shape is itself behavior: a module without
   an interface hides its invariants.
