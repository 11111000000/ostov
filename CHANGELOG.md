# Changelog

## v0.3.0 — trust

The gate earns the right to be believed by strangers: every run
names its provenance, a real SCIP indexer feeds the pipeline, the
structure itself becomes judgable, and a foreign project enters
with one command.

- **Provenance** (ADR 0020): check and verify-gate reports carry
  the tool, the extractor and the git revision next to the
  verdict; the subject digest binds what was checked.
- **SCIP end-to-end** (ADR 0016 battle): a real scip-typescript
  index parses, resolves cross-file uses and passes the manifest —
  proven on another tool's data, not on our fixtures.
- **Graph rules** (ADR 0021): `acyclic` and `levels_at_most N` —
  the structure is judgable; a cycle refutes with the blocked
  nodes.
- **ostov init** (ADR 0022): one command writes a template policy
  (EDIT-ME- fact rule, acyclic, levels_at_most 6) and an empty
  baseline; refuses to overwrite.
- **Gate maturity**: graph rule verdicts join the gate; rule
  validation at startup; the scenario gates the project's own
  dune graph.

## v0.2.0 — leaving home

- **SCIP extractor** (ADR 0016): symbol facts from SCIP JSON
  indexes without a protobuf dependency; both protojson spellings
  accepted.
- **verify-gate and check --format** (ADR 0017): the certificate
  loop closes from the command line; five report formats.
- **The ratchet baseline** (ADR 0018): decision memory on disk —
  violation, owner, reason, optional expiry; a passing run shrinks
  the baseline, a refuted run never writes.

## v0.1.0 — the fractal skeleton

- Typed relations, the verdict lattice, facts and capability
  manifests, certificates, the negative-control engine.
- The dune extractor and ostov check/certify.
- mathc dogfooding from the first commit: claims with controls.
