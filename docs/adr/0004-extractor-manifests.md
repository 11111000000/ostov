---
status: accepted
---

# Extractor capability manifests

## Context

A tool's honesty lives at its boundaries. easement names its limits in
prose; but prose is read by a human, not by a rule. The blindness "Kotlin
is imports-only" must be a machine-readable fact.

## Decision

Every extractor publishes a manifest: the language, the version, the
relations it sees (of the five), and its named blindness. A rule that
needs relations absent from the manifest returns `unknown` with the gap
named, never a silent `pass`.

## Consequences

- Coverage gaps are part of the verdict, not a footnote.
- A change of extractor version is visible in provenance and ages the
  observation.
- The manifest is a versioned format; extending the vocabulary goes
  through an ADR.
