---
status: accepted
---

# Evidence records and the broken-tool exit

## Context

ADR 0005 promised the full mathc exit-code contract and evidence
records. The CLI implements `0`, `1`, `2` and `3`; the missing pieces
are `5` (the tool itself broke) and a record that names what was
checked, with what verdict, and when.

## Decision

- `lib/evidence.ml` defines the record of one verification run: a
  non-empty command, the subject certificate, the verdict and the
  caller's clock. `exit_code` maps `holds` and `exempt` to `0`,
  `refuted` to `1`, `unknown` to `3` — unknown never exits `0`.
- `ostov verify-cert` prints the evidence record as strict JSON and
  exits by the verdict: the exit code and the record agree by
  construction.
- An unexpected internal failure exits `5`: a broken tool is not an
  invocation error (`2`) and not a refutation (`1`).
- The codecs in `lib/format/codec.ml` gain strict verdict and evidence
  records: a missing field, an unknown field, a wrong version and a
  wrong shape are errors that name the field.

## Consequences

- Evidence stays pure: the CLI passes the clock and the command line;
  the module reads neither.
- The record carries the subject certificate, so a reader can bind
  the verdict to what was checked without re-running the check.
- The exit-code contract of ADR 0005 is complete: `0`, `1`, `2`, `3`,
  `5`.
- The laws live in `test/evidence_laws.ml` and `test/format_laws.ml`;
  the scenario in `test/check_cli.sh` checks the emitted record.
