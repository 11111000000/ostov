---
status: accepted
---

# The gate: policy as data, qualified names, and the self-check

## Context

The loop of Ostov — extractor, graph, policy, ratchet, certificate,
report, exit codes — exists as laws but not as one command. Two
pieces were missing: the policy had no wire schema, and the
extractor's declared blindness («a library and an executable with
the same name collapse into one node») turned the project's own
graph into a false cycle: the executable `ostov` imports the library
`ostov`, so the merged node imports itself.

## Decision

- **Policy as data.** `lib/format/codec.ml` gains a strict JSON wire
  schema for policy files: `{"schema_version": 1, "rules": [...]}`,
  each rule carrying `name`, `because`, `relations` and `forbids`; a
  predicate is a single-key object — `relation`, `source_prefix`,
  `target_prefix`, `any`, `all`, `not`. Decoding is strict: a missing
  field, an unknown field, two condition keys, a wrong version and an
  unknown relation are errors that name the field. `policy_digest`
  is the SHA-256 over the sorted canonical rule encodings:
  order-independent, duplicate-sensitive.
- **Qualified stanza names.** The extractor qualifies the source:
  `library:X`, `executable:X`, `test:X`. The same-name collapse
  blindness is gone — an executable importing the library of the
  same name no longer imports itself.
- **`ostov extract <dune-file>...`** accepts several files and
  yields the canonically sorted union of their facts.
- **`ostov check <policy.json> <dune-file>...`** decodes the policy,
  validates every rule, extracts the facts of every file, and joins
  the verdict of every rule over the extractor's manifest. It prints
  the JSON report (subject: the checked files) and exits by the
  verdict: `0` holds, `1` refuted, `2` invocation error, `3`
  unknown — a rule the manifest cannot see makes the whole run
  `unknown`.
- **`ostov certify <policy.json> <dune-file>...`** builds the graph
  of the extracted facts and issues the verdict certificate of
  ADR 0003 under the policy digest, printed as strict JSON. A
  cyclic graph refuses to certify: the refusal names the blocked
  nodes and exits `3` — the gate never invents a topological order.

## Consequences

- Ostov checks itself: the scenario extracts the project's own four
  dune files, checks a real policy over them, and certifies the
  graph — the fractal loop closes with exit codes and a certificate.
- The ratchet stays a module: a baseline file format arrives with
  its own ADR when a policy engine uses it in anger.
- The certificate wire schema is strict and versioned like every
  other format; decoding rejects unknown fields and wrong shapes.
