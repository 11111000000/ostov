# Architecture

## Now (v0.0.1)

```
lib/relation.{ml,mli}    the five typed relations
lib/verdict.{ml,mli}     the verdict lattice: holds/refuted/unknown/exempt
lib/facts.{ml,mli}       one typed edge; the capability manifest of an extractor
lib/cert.{ml,mli}        the certificate: digest and count over the fact multiset
lib/control.{ml,mli}     the negative-control engine over fact-list checkers
lib/ratchet.{ml,mli}     the ratchet: a baseline that only shrinks, with terms
lib/evidence.{ml,mli}    evidence records and the mathc exit codes
lib/policy.{ml,mli}      policy as data: a because, declared relations, composable forbids
lib/graph.{ml,mli}       the typed graph: content-addressed, incremental, topological order
lib/extractor.{ml,mli}   the first extractor: dune files to imports facts
lib/format/codec.{ml,mli} strict versioned JSON codecs for facts, manifests and certificates
bin/ostov.ml             the CLI: cert, extract, verify-cert, control
test/laws.ml             the lattice laws (accepting and rejecting)
test/facts.ml            the manifest laws (accepting and rejecting)
test/cert_laws.ml        the certificate laws (accepting and rejecting)
test/control_laws.ml     the control-protocol laws (accepting and rejecting)
test/ratchet_laws.ml     the ratchet laws (accepting and rejecting)
test/evidence_laws.ml    the evidence laws (exit codes, record shape)
test/policy_laws.ml      the policy laws (composing, blindness, violations)
test/graph_laws.ml       the graph laws (canonical shape, digest, certificate)
test/extractor_laws.ml   the extractor laws (manifest consistency, strictness)
test/format_laws.ml      the codec laws (accepting and rejecting)
test/repository_lints.ml the repository shape: .mli, closed vocabulary
test/check_cli.sh        the CLI user scenario
```

Purity: `lib/` knows nothing about files or processes; the tests read
the repository tree, and that is what makes them different from the
modules.

## The planned modules, in order of appearance

- `ostov_report` — text/json/sarif/mermaid/d2.

The rule for a module's appearance: an ADR first, then the interface
(.mli), then the laws, then the implementation.
