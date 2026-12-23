---
status: accepted
---

# The SCIP extractor: symbol facts without a protobuf dependency

## Context

The dune extractor sees only library-level dependencies — module and
symbol architecture is invisible. SCIP is the industry-standard
index format: every language has an indexer emitting occurrences,
definitions and symbol relationships. The obstacle is the encoding:
SCIP is protobuf, and a protobuf library is a new external contract
Ostov would have to carry forever.

## Decision

- Ostov consumes **SCIP JSON** — the protoc-JSON mapping the official
  `scip` CLI emits with `scip convert --to-json`. The pipeline is:
  an indexer produces `index.scip`, the scip CLI converts it, Ostov
  reads the JSON. No protobuf dependency enters the tree.
- The reader is **strict in what it reads, lenient in what it
  ignores**: `documents`, `symbol_information`, `relativePath`,
  `symbol`, `symbol_roles`, `relationships` are typed and wrong
  shapes are named errors — while unknown fields of the evolving
  SCIP schema are ignored, because forward compatibility is the
  format's own mechanism. Empty sections that protojson omits read
  as empty.
- The facts are honest to what SCIP actually knows:
  - an occurrence with the definition bit set (`symbol_roles` bit 0)
    defines its symbol in its document;
  - every other occurrence of a symbol defined in another document
    is a `uses_symbol` fact from this document to the defining one;
  - a relationship of kind `Implementation` between two symbols
    defined in two documents is an `implements_nominal` fact.
- Nodes are **document paths** (`relativePath`), not symbols: the
  architecture Ostov judges in v0.2 lives between files. External
  symbols without a defining document are skipped and named in the
  manifest, as is everything else the format does not carry — call
  semantics, write/read distinctions beyond definition-vs-use,
  reference-lookup relationships, positions, metadata.

## Consequences

- The polyglot claim becomes real without a single new dependency:
  any SCIP indexer (scip-ocaml, scip-typescript, scip-go, ...)
  feeds the same facts pipeline.
- Call graphs stay invisible until a format carries them; the
  manifest says so — the promised blindness, not a silent gap.
- `ostov extract-scip <index.scip.json>` prints the facts with the
  strict facts codec; a malformed index is an error, never an
  empty success.
- The laws live in `test/scip_laws.ml` on fixture indexes; the
  sensitivity is proven by a control that makes the extractor emit
  facts outside its manifest.
