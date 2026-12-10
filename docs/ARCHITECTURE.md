# Architecture

## Now (v0.0.1)

```
lib/relation.{ml,mli}    the five typed relations
lib/verdict.{ml,mli}     the verdict lattice: holds/refuted/unknown/exempt
lib/facts.{ml,mli}       one typed edge; the capability manifest of an extractor
bin/ostov.ml             the CLI skeleton
test/laws.ml             the lattice laws (accepting and rejecting)
test/facts.ml            the manifest laws (accepting and rejecting)
test/repository_lints.ml the repository shape: .mli, closed vocabulary
```

Purity: `lib/` knows nothing about files or processes; the tests read
the repository tree, and that is what makes them different from the
modules.

## The planned modules, in order of appearance

- `ostov_cert` — certificates and `verify-cert`.
- `ostov_ratchet` — a baseline that auto-shrinks and carries terms.
- `ostov_control` — synthesis of minimal violating artifacts.
- `ostov_evidence` — the mathc bridge: evidence records, exit codes.
- `ostov_policy` — policy as data: a schema, a mandatory `because`,
  composable conditions.
- `ostov_graph` — the typed graph, content-addressed, incremental.
- `ostov_facts` on disk — the fact format and the extractor manifests.
- `ostov_report` — text/json/sarif/mermaid/d2.

The rule for a module's appearance: an ADR first, then the interface
(.mli), then the laws, then the implementation.
