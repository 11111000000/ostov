---
status: accepted
---

# Strict versioned JSON codecs for facts and manifests

## Context

Facts and manifests must live on disk and cross process boundaries.
math-coding's practice applies: strict versioned codecs, no silent field
loss, no hand-written parsers — JSON goes through yojson.

## Decision

`lib/format/codec.ml` encodes and decodes `Facts.fact` and
`Facts.manifest` as deterministic JSON with an explicit `schema_version`
of 1. Decoding is strict: a missing field, an unknown extra field, a
wrong type, a wrong version, an unknown relation name and a duplicated
relation are errors that name the field and the problem.

## Consequences

- The codec checks the shape; `Facts.validate_manifest` checks the
  semantics (non-empty names). Layering, not duplication: a manifest
  with an empty language decodes and then fails validation.
- Round-trip, rejection and determinism are law-tested; the sensitivity
  of the strictness is proven by a control that starts accepting
  unknown fields.
- A new schema version arrives only through a new ADR.
