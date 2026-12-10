---
status: accepted
---

# Typed relations instead of a single "depends on"

## Context

easement (ADR 0003, "a dependency is a written name") reduced every code
relation to one kind of edge. The price: member calls, DI, events and Go's
structural typing fell out of the model, while the headline promised
"architecture". Deptrac solves the same problem differently — layers over
classes — but also with a single edge kind.

## Decision

The Ostov graph carries five typed relations: `imports`, `uses_symbol`,
`implements_nominal`, `satisfies_structural`, `calls`. A rule names the
relations it reads; an extractor names the relations it sees.

## Consequences

- A rule "the service must not call the storage" reads `uses_symbol` and
  `calls`, not imports.
- `satisfies_structural` closes the Go duplicated-interface scenario: a
  match of method sets is a computable fact, not a written name.
- The vocabulary is closed and lint-checked; a new relation arrives only
  through a new ADR.
