---
status: proposed
---

# A certificate for every green

## Context

None of the six linters we studied emits a checkable certificate: pass is a
bit, and re-verification needs a full run. Yet graph properties have cheap
certificates: acyclicity is confirmed by a topological order, an allow-list
by the list of edges.

## Decision

Every `ostov check` emits a certificate: digests of the graph and the
policy, a topological order, the list of edges, and provenance (the SHA,
the extractor versions, the environment fingerprint, the time).
`ostov verify-cert` re-checks the verdict in O(edges) without re-indexing.

## Consequences

- Green becomes a re-verifiable claim, not a promise.
- Provenance closes the forged "local run" scenario.
- The certificate is versioned; an old format is rejected explicitly.
