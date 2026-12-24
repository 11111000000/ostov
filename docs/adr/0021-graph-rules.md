---
status: accepted
---

# Graph rules: the policy judges structure

## Context

ADR 0011 scoped the policy to per-fact rules: conditions over one
fact, composed. But the architecture people declare is also
structural: the dependency graph must not contain cycles, and its
depth must stay shallow. Today a cycle refutes nothing — it only
blocks certification. The structure deserves a verdict of its own.

## Decision

- The graph gains `levels`: Kahn's algorithm returns its rounds —
  each round is one topological level, sorted; a cycle is an error
  naming the blocked nodes. `topological` is the concatenation of
  the levels (same output as before, one implementation).
- The policy gains **graph rules**: `name`, `because`, the
  relations the rule needs visible, and a `demand` — `Acyclic`, or
  `Levels_at_most N` (the graph must not exceed N topological
  levels).
- `judge_graph` renders a graph rule to a verdict over the whole
  extracted graph: blindness first — a relation the manifest does
  not list makes the rule `unknown` — then the demand: a cycle is
  `refuted` with the blocked nodes, depth beyond the limit is
  `refuted` with the numbers.
- The policy file carries `graph_rules` next to `rules`; the field
  is optional and additive — policy files without it read as no
  graph rules. `policy_digest` binds both kinds.
- The gate judges both kinds: fact violations through the ratchet
  (the baseline ratifies debts), graph rules directly — structure
  is never ratifiable debt in v0.3.

## Consequences

- A cycle is now a first-class violation: the gate names it, the
  report renders it, the exit code is `1`. Certification still
  refuses independently — a cyclic graph is refuted twice, once as
  a gate verdict and once as an uncertifiable subject.
- Levels are the honest structural metric: batch-Kahn rounds are
  deterministic, sorted and human-readable; deeper is worse, and
  the rule says how deep is too deep.
- The wire schema of the policy stays version 1 — `graph_rules` is
  additive, absent reads as none.
- The laws live in `test/policy_laws.ml` (judging, blindness) and
  `test/graph_laws.ml` (levels); the scenario gates the project's
  own dune graph — acyclic and within levels.
