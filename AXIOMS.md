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
- A facts file is a JSON array; each element decodes by the strict
  fact codec; a non-array top level and any element error are errors
  that name the element and the field.
- A certificate encodes with exactly `schema_version` (1),
  `facts_digest` (64 lowercase hex characters) and `fact_count`
  (non-negative); decoding is strict.
- The codec checks the shape; `Facts.validate_manifest` checks the
  semantics: layering, not duplication.
- Carriers: `lib/format/codec.ml`; the laws live in
  `test/format_laws.ml`; their sensitivity is proven by a control that
  accepts unknown fields.

## The laws of the CLI

- `ostov cert <facts.json>` decodes the facts file, computes the
  certificate and prints it; a decode or usage error exits `2`.
- `ostov verify-cert <certificate.json> <facts.json>` exits `0` only
  when digest and count both agree; a mismatch exits `1`; a decode or
  usage error exits `2`.
- `ostov control <manifest.json>` validates the manifest and prints
  the synthesized minimal violation; a manifest that sees every
  relation has nothing to synthesize and exits `3` — unknown, not
  success.
- Carrier: `bin/ostov.ml`; the scenario lives in `test/check_cli.sh`;
  its sensitivity is proven by a control that turns the mismatch exit
  into success.

## The laws of the ratchet

- A baseline entry is a violating fact and a term: a non-empty owner,
  a non-empty reason and an optional expiry on the caller's clock.
- `check ~now baseline violations` joins one verdict per violation: a
  baseline violation with a valid term is `exempt` and names the owner
  and the reason; a new violation and an expired term are `refuted`
  and name the fact. Worst-wins: one new violation refutes the run.
- `shrink baseline violations` keeps only the entries whose
  violations are still present, in canonical order (source, target,
  relation name); it never adds an entry.
- Carriers: `lib/ratchet.ml`; the laws live in `test/ratchet_laws.ml`;
  their sensitivity is proven by a control that turns a new violation
  into an exemption.

## The laws of evidence

- An evidence record names one run: a non-empty command, the subject
  certificate, the verdict and the caller's clock.
- `exit_code` maps `holds` and `exempt` to `0`, `refuted` to `1` and
  `unknown` to `3`; only a passing verdict exits `0`.
- `ostov verify-cert` prints the record as strict JSON and exits by
  the verdict; an unexpected internal failure exits `5` — a broken
  tool is neither an invocation error nor a refutation.
- The verdict and evidence codecs are strict: a missing field, an
  unknown field, a wrong version and a wrong shape name the field.
- Carriers: `lib/evidence.ml`, `lib/format/codec.ml`; the laws live in
  `test/evidence_laws.ml` and `test/format_laws.ml`; the scenario in
  `test/check_cli.sh`.

## The laws of policy

- A rule is data: a non-empty `name`, a non-empty `because`, the
  non-empty set of `relations` it reads (no duplicates) and a
  composable `forbids` condition over one fact — relations, source
  and target prefixes, `all`, `any`, `not`.
- A predicate names no relation the rule does not read; empty
  prefixes and empty compositions are invalid.
- `check manifest rule facts` joins blindness and violations: a rule
  that reads a relation the manifest does not list is `unknown` and
  never passes; a fact inside the rule's relations that matches
  `forbids` is `refuted` and names the rule and the fact. A blind
  rule that still found a violation is `refuted` with both reasons.
- Carriers: `lib/policy.ml`; the laws live in `test/policy_laws.ml`;
  their sensitivity is proven by a control that pretends every
  relation is visible.

## The laws of the graph

- The graph is canonical: nodes are the sorted, unique endpoints of
  the fact multiset; edges are the facts in canonical order (source,
  target, relation name). `of_facts` is exactly the fold of `add`s
  over `empty`; `remove` drops one occurrence.
- `digest` is the SHA-256 of the canonical serialization (nodes,
  then edges): order-independent and duplicate-sensitive — the
  content address of the graph.
- `topological` runs Kahn's algorithm over all edges: a DAG yields a
  deterministic order; a cycle yields an error that names the blocked
  nodes. A cyclic graph refuses to certify.
- The verdict certificate carries the digests of the graph and the
  policy, the topological order and the edge list. `verify` holds
  only when every part agrees — digest, policy, edges, and the order
  is a permutation of the nodes in which every edge points forward.
  Re-verification is linear in nodes and edges; the CLI binding
  arrives with the closing step.
- Carriers: `lib/graph.ml`; the laws live in `test/graph_laws.ml`;
  their sensitivity is proven by a control that accepts an order
  with backward edges.

## The laws of the first extractor

- The extractor of dune files sees only `imports`: every `library`,
  `executable` or `test` stanza with a plain `(name X)` field yields
  one fact per plain atom in `(libraries ...)` — source `X`, target
  the dependency — in canonical order.
- The manifest declares the blindness: module-level opens, uses,
  matches and calls; variable, selected and non-atom dependencies;
  directories without a dune file; the collapse of same-named
  library and executable.
- The manifest accepts every fact the extractor produces; a control
  violation still exists outside its sight.
- Malformed input is an error, never an empty success.
- Carrier: `lib/extractor.ml`; the laws live in
  `test/extractor_laws.ml`; their sensitivity is proven by a control
  that makes the extractor emit facts outside its manifest.

## The laws of the report

- Every renderer derives from the verdict or the graph alone and is
  deterministic: the same input renders the same output.
- The SARIF level is `pass` exactly for a passing verdict, `error`
  for `refuted` and `warning` for `unknown`; an unknown is never
  rendered as a pass.
- `text`, `json` and `sarif` name the subject and carry the
  verdict's own words; `mermaid` and `d2` render the graph as one
  labelled edge per fact.
- Carrier: `lib/report.ml`; the laws live in `test/report_laws.ml`;
  their sensitivity is proven by a control that levels an unknown as
  a pass.

## The laws of the gate

- The policy is data: a policy file is `{"schema_version": 1,
  "rules": [...]}`, a rule carries `name`, `because`, `relations`
  and a composable `forbids`; a predicate is a single-key object.
  Decoding is strict — a missing field, an unknown field, two
  condition keys, a wrong version and an unknown relation are errors
  that name the field.
- `policy_digest` is the SHA-256 of the sorted canonical rule
  encodings: order-independent and duplicate-sensitive.
- `check` decodes the policy, validates every rule, extracts the
  facts of every dune file, joins the verdict of every rule over the
  extractor's manifest and exits by the verdict: `0` holds, `1`
  refuted, `2` invocation error, `3` unknown.
- `certify` issues the verdict certificate of ADR 0003 under the
  policy digest; a cyclic graph refuses — the refusal names the
  blocked nodes and exits `3`.
- `verify-gate` re-checks a verdict certificate in one linear pass:
  decode, rebuild the graph from the current dune files, recompute
  the policy digest; `holds` only when digest, policy digest, edges
  and order all agree — exit `0` holds, `1` refuted, `2` invocation
  error.
- `check --format text|json|sarif|mermaid|d2` renders through the
  report: the verdict for text, json and sarif, the graph for
  mermaid and d2; `json` is the default and an unknown format exits
  `2`.
- Carriers: `lib/format/codec.ml`, `bin/ostov.ml`; the laws live in
  `test/format_laws.ml`; the scenario lives in `test/check_cli.sh`.

## The laws of the SCIP extractor

- The reader of a SCIP JSON index is strict in what it reads and
  lenient in what it ignores: `documents`, `relativePath`, `symbol`,
  `symbol_roles`, `relationships` and `kinds` are typed, and wrong
  shapes are named errors, while unknown fields of the evolving
  SCIP schema are ignored and empty sections protojson omits read
  as empty.
- An occurrence with the definition bit set defines its symbol in
  its document; every other occurrence of a symbol defined in
  another document is a `uses_symbol` fact to the defining
  document; a self-reference yields nothing.
- A relationship of kind `Implementation` between symbols defined in
  two documents is an `implements_nominal` fact; other relationship
  kinds are skipped.
- External symbols without a defining document are skipped and
  named in the manifest; the manifest accepts every fact the
  extractor produces; a control violation still exists outside its
  sight.
- Carrier: `lib/scip.ml`; the laws live in `test/scip_laws.ml`;
  their sensitivity is proven by a control that makes the extractor
  emit `imports` outside its manifest.

## The laws of the gate

- The policy is data: a policy file is `{"schema_version": 1,
  "rules": [...]}`, a rule carries `name`, `because`, `relations`
  and a composable `forbids`; a predicate is a single-key object.
  Decoding is strict — a missing field, an unknown field, two
  condition keys, a wrong version and an unknown relation are errors
  that name the field.
- `policy_digest` is the SHA-256 of the sorted canonical rule
  encodings: order-independent and duplicate-sensitive.
- `check` decodes the policy, validates every rule, extracts the
  facts of every dune file, joins the verdict of every rule over the
  extractor's manifest and exits by the verdict: `0` holds, `1`
  refuted, `2` invocation error, `3` unknown.
- `certify` issues the verdict certificate of ADR 0003 under the
  policy digest; a cyclic graph refuses — the refusal names the
  blocked nodes and exits `3`.
- Carriers: `lib/format/codec.ml`, `bin/ostov.ml`; the laws live in
  `test/format_laws.ml`; the scenario lives in `test/check_cli.sh`.

## The laws of the SCIP extractor

- The reader of a SCIP JSON index is strict in what it reads and
  lenient in what it ignores: `documents`, `relativePath`, `symbol`,
  `symbol_roles`, `relationships` and `kinds` are typed, and wrong
  shapes are named errors, while unknown fields of the evolving
  SCIP schema are ignored and empty sections protojson omits read
  as empty.
- An occurrence with the definition bit set defines its symbol in
  its document; every other occurrence of a symbol defined in
  another document is a `uses_symbol` fact to the defining
  document; a self-reference yields nothing.
- A relationship of kind `Implementation` between symbols defined in
  two documents is an `implements_nominal` fact; other relationship
  kinds are skipped.
- External symbols without a defining document are skipped and
  named in the manifest; the manifest accepts every fact the
  extractor produces; a control violation still exists outside its
  sight.
- Carrier: `lib/scip.ml`; the laws live in `test/scip_laws.ml`;
  their sensitivity is proven by a control that makes the extractor
  emit `imports` outside its manifest.

## Observations

1. Merging reasons is a set: `refuted "a; b"` equals the result of any
   order of merging. That is a law, not an implementation detail.
2. Checking the repository shape is itself behavior: a module without
   an interface hides its invariants.
