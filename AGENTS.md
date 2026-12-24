# AGENTS.md — Ostov

A universal architecture gate: typed relations, a verdict lattice,
certificates, negative controls.

## Commands

```sh
nix develop -c dune build --root .
nix develop -c dune runtest --root . --force
mathc run --changed
mathc map
mathc next
```

## Architecture

- `lib/` — pure types and laws, no I/O; every module has an `.mli`.
- `bin/` — the CLI.
- `test/` — lattice laws, manifest laws and repository lints.
- `docs/` — architecture and ADRs; a contract changes through an ADR.
- `spec.json` — the project's claims; change them through `mathc`
  only, never by hand.

## Before changing anything

Read `PHILOSOPHY.md`, `AXIOMS.md` and the ADR of the contract you
touch. The canonical philosophy stands on its own; architecture does
not replace it. Russian versions of the base documents carry the `_ru`
suffix.

## Practices and prohibitions

- Do not add a parallel verdict model or an old implementation next to
  the new one.
- Do not weaken the lattice laws: `unknown` never passes, `refuted`
  absorbs.
- Do not change the repository shape without an ADR: core modules
  require `.mli` interfaces.
- Do not lose errors: codecs stay strict and versioned.
- Do not issue `holds` without freshness and a proven control.
- After changes: `git diff --check`, the build, all tests, and the
  actual user scenario. Red checks stop the commit.

<!-- math-coding:begin -->
## math-coding in this project

v0.1 fractal skeleton: typed verdict lattice and closed relation model

16 claim(s).

```sh
mathc run --changed # daily
mathc run # full gate
```

Verbs: mathc help mathc init mathc goal mathc environment mathc add mathc run mathc map mathc next mathc context mathc waive mathc record mathc install mathc doctor mathc compact mathc adopt mathc import-adr mathc import-junit mathc authorize mathc approve mathc re-evaluate mathc review-source mathc review-decision mathc migrate mathc mcp mathc archive mathc bundle mathc amend mathc dormant mathc activate
<!-- math-coding:end -->
