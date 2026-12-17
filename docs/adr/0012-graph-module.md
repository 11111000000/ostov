---
status: accepted
---

# The typed graph and the verdict certificate

## Context

The facts are edges without a home: the policy judges lists, the
ratchet stores lists, but nothing owns the structure. ADR 0003
sketched the verdict certificate — digests of the graph and the
policy, a topological order, the list of edges — and left it planned
until the graph gained digests of its own.

## Decision

`lib/graph.ml` is the typed multigraph over facts:

- the graph is canonical: nodes are the sorted, unique endpoints of
  the edges; edges are the fact multiset in canonical order (source,
  target, relation name);
- `add` inserts a fact incrementally, `remove` drops one occurrence,
  and `of_facts` is exactly the fold of `add`s over `empty`;
- `digest` is the SHA-256 of the canonical serialization (nodes,
  then edges): content-addressed, order-independent,
  duplicate-sensitive;
- `topological` runs Kahn's algorithm over all edges: a DAG yields a
  deterministic order; a cycle yields an error that names the blocked
  nodes.

The verdict certificate carries the graph digest, the policy digest
(opaque: the policy serializer arrives with the CLI that reads it),
the topological order and the edge list. `verify ~policy_digest
certificate graph` holds only when every part agrees: digest, policy,
edges, and the order is a permutation of the nodes in which every
edge points forward.

## Consequences

- Re-verification is linear in nodes and edges: one digest, one edge
  comparison, one pass over the order. The O(edges) sketch of ADR
  0003 becomes O(nodes + edges), stated honestly.
- The position lookup uses a local hashtable; nothing mutable
  escapes the function.
- Provenance is not duplicated here: the evidence record of ADR 0010
  carries the command, subject, verdict and clock.
- A cyclic graph refuses to certify: no topological order exists,
  and the error names the blocked nodes instead of inventing one.
- The CLI over verdict certificates arrives with the closing step.
- The laws live in `test/graph_laws.ml`; the sensitivity is proven
  by a control that accepts an order with backward edges.
