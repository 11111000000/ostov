---
status: accepted
---

# The first extractor: dune libraries

## Context

The graph and the policy judge facts, but nothing produces facts from
real code. The first extractor must be precise enough to trust and
small enough to review. A dune file is already an S-expression that
names its stanza and its dependencies — the dependency skeleton of
the project itself.

## Decision

`lib/extractor.ml` is pure: it takes the *text* of a dune file and
returns facts.

- A tiny S-expression reader tokenizes the text: parentheses,
  whitespace-separated atoms, `;` line comments.
- Every `library`, `executable` or `test` stanza with a plain
  `(name X)` field yields one fact per plain atom in
  `(libraries ...)`: relation `imports`, source `X`, target the
  dependency. The output is canonically sorted and does not depend
  on stanza order.
- Everything else is blindness, not silence: the manifest declares
  only `imports` and names what the extractor cannot see —
  module-level opens, uses, matches and calls; variable and selected
  dependencies; non-atom dependencies; directories without a dune
  file; the collapse of same-named library and executable.
- Malformed input is an error, never an empty success: an unclosed
  stanza or a stray parenthesis is returned as `Error` naming the
  problem.

`ostov extract <dune-file>` reads a file, extracts its facts and
prints them with the strict facts codec; a decode or parse error
exits `2`. The I/O stays in `bin/`; the laws stay in `lib/`.

## Consequences

- The extractor's own manifest accepts every fact it produces — a
  law, not a hope: the tool never emits what it declares invisible.
- `Control.synthesize` on the manifest derives a violation the
  extractor cannot see — the negative-control bridge works in both
  directions.
- The scenario extracts the project's own `lib/dune`: Ostov becomes
  its own first subject.
- Multi-language extractors (tree-sitter, SCIP) arrive later with
  their own ADRs; the dune extractor is the precision floor they
  must reach.
