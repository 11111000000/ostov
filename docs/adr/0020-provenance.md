---
status: accepted
---

# The provenance of a run

## Context

ADR 0003 promised provenance in every certificate: the SHA, the
extractor versions, the environment fingerprint, the time. The
closing step split the promise honestly — the certificate binds the
subject, the evidence record attests the run — but the gate's own
report still does not name what was checked, by what and at which
revision. A green without provenance is an opinion.

## Decision

`lib/provenance.ml` names a run: the tool and its version, the
extractor and its version, and the revision of the checked
repository when it is a git repository (`git rev-parse HEAD`;
absent otherwise — absent fields are omitted from the wire, the
protojson style).

The check and verify-gate reports carry the provenance and the
subject digest (`facts_digest`, `fact_count`) next to the verdict:
a green names what was checked, by what and at which revision, in
one document. The text, sarif, mermaid and d2 formats are
unchanged.

The certificate stays a pure subject binding — provenance lives in
the report, per the ADR 0010 layering. The deeper environment
fingerprint (nix store paths, libc) is deferred until a forgery
demands it.

## Consequences

- `verify-gate` gets the same provenance as `check`: the
  re-checking run attests itself too.
- The report JSON grows `facts` and `provenance` objects; the
  schema stays at version 1 before the first release, and the
  fields are additive.
- The laws live in `test/report_laws.ml`; the scenario greps the
  git sha, the extractor and the subject digest in a real gate run.
