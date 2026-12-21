---
status: accepted
---

# The report: rendering strictly from the verdict

## Context

Every module produces structure — verdicts, graphs, evidence — but
nothing speaks to humans and tools. The report is the last planned
module of ARCHITECTURE: text, json, sarif, mermaid and d2, each
deriving from the verdict or the graph alone.

## Decision

`lib/report.ml` renders, never judges:

- `level` maps the verdict to the SARIF level: `pass` exactly for a
  passing verdict, `error` for `refuted`, `warning` for `unknown` —
  an unknown is never rendered as a pass;
- `text` is one line: `subject: verdict`;
- `json` is a deterministic report object: `schema_version` (1),
  `subject`, `verdict` and, for every kind except `holds`, `reason`;
- `sarif` is a SARIF 2.1.0 run with one result whose level follows
  the verdict and whose message names the subject;
- `mermaid` and `d2` render the graph as one labelled edge per fact.

## Consequences

- Rendering is pure and deterministic: the same verdict or graph
  always renders the same output; no renderer reads a clock, a file
  or the environment.
- The report cannot contradict the check: it has no verdict of its
  own — it borrows the one it renders.
- The CLI binding (formats over real runs) arrives with the closing
  step.
- The laws live in `test/report_laws.ml`; the sensitivity is proven
  by a control that levels an unknown as a pass.
