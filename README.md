# Ostov

Universal architecture quality gate. Ostov builds a typed relation graph of a
polyglot codebase and checks it against a declared architecture — with a
verdict lattice instead of a bit, certificates instead of promises, and
negative controls instead of trust.

**Status: v0.3.0 — the gate leaves home.** The domain exists and is law-tested:
five typed relations, the verdict lattice with fail-closed joins. The
repository dogfoods math-coding from its first commit.

## Principles

1. **Ontology before tooling** — five typed relations, not one «dependency»;
   every rule names the relations it reads ([ADR 0001](docs/adr/0001-typed-relations.md)).
2. **A verdict is a lattice** — `Holds / Refuted / Unknown / Exempt`; an
   unknown never silently becomes a pass ([ADR 0002](docs/adr/0002-verdict-lattice.md)).
3. **Green is checkable** — every pass ships a certificate;
   `ostov verify-cert` re-checks it in O(edges) ([ADR 0003](docs/adr/0003-certificates.md)).
4. **Extractors confess** — a machine-readable capability manifest per
   extractor; blindness is named, never silent ([ADR 0004](docs/adr/0004-extractor-manifests.md)).
5. **A verifier, not a methodology** — exit codes, evidence and controls are
   mathc-compatible by design ([ADR 0005](docs/adr/0005-mathc-bridge.md)).

The full reasoning lives in [PHILOSOPHY.md](PHILOSOPHY.md); the
computable contract of the current implementation lives in
[AXIOMS.md](AXIOMS.md).

## Commands

```sh
nix develop -c dune build --root .
nix develop -c dune runtest --root . --force
mathc run --changed   # daily gate
mathc run             # full gate
```

## Quickstart

```sh
ostov init
# edit the EDIT-ME- rule in ostov-policy.json
ostov check ostov-policy.json <dune-file>... --baseline ostov-baseline.json
```

## Usage

```sh
ostov init
ostov cert facts.json > certificate.json
ostov extract lib/dune > facts.json
ostov extract-scip index.scip.json > scip-facts.json
ostov check policy.json lib/dune lib/format/dune bin/dune test/dune
ostov check policy.json lib/dune --baseline baseline.json
ostov check policy.json lib/dune --format sarif > report.sarif
ostov certify policy.json lib/dune lib/format/dune bin/dune test/dune
ostov verify-gate certificate.json policy.json lib/dune lib/format/dune bin/dune test/dune
ostov waive baseline.json --relation imports --source a --target b --by az --reason "legacy" --valid-for 90 --recovery "rewrite"
ostov verify-cert certificate.json facts.json
ostov control manifest.json
```

Exit codes: `0` holds, `1` refuted, `2` invocation error, `3` unknown;
`5` is reserved for a broken tool.

## Structure

- `lib/` — pure domain: `relation`, `verdict`, `facts`, `cert`,
  `control`, `ratchet`, `evidence`, `policy`, `graph`, `extractor`,
  `scip`, `report`, `provenance`, `format/codec`. No I/O, an `.mli` for every
  module.
- `bin/` — the CLI.
- `test/` — law suites: lattice, facts, certificates, controls,
  ratchet, evidence, policy, graph, extractor, codecs, repository
  shape, report, scip (accepting and rejecting).
- `docs/` — architecture and ADRs.
- `spec.json` — the math-coding claims of the project itself.

## License

MIT.
