---
status: accepted
---

# CLI commands over existing modules

## Context

The domain core already carries certificates and the negative-control
engine, but the CLI is a skeleton: no user scenario, no exit codes, no
file format for a facts list or a certificate. ARCHITECTURE.md names
this step «the CLI over what exists».

## Decision

- `ostov cert <facts.json>` decodes a strict JSON array of facts,
  computes the certificate and prints it as strict JSON.
- `ostov verify-cert <certificate.json> <facts.json>` re-checks the
  digest and the count: `0` holds, `1` refuted, `2` invocation or
  format error.
- `ostov control <manifest.json>` validates the manifest and prints
  the synthesized minimal violation; a manifest that sees every
  relation has nothing to synthesize and exits `3` — unknown, not
  success; an invalid manifest exits `2`.
- A facts file is a JSON array whose elements decode by the strict
  fact codec of ADR 0006. A certificate is a strict JSON object with
  `schema_version` (1), `facts_digest` (64 lowercase hex characters)
  and `fact_count` (non-negative).
- The CLI stays thin: all I/O lives in `bin/`; the codecs and their
  laws stay in `lib/` and `test/`.

## Consequences

- Exit codes follow ADR 0005 on the implemented paths; `5` stays
  reserved for a broken tool.
- The user scenario is law-tested by `test/check_cli.sh` and covered
  by a mathc claim whose control turns the mismatch exit into
  success.
- The verdict certificate of ADR 0003 (graph and policy digests,
  topological order) remains planned; this ADR covers only the
  facts-multiset certificate.
