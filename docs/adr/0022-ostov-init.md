---
status: accepted
---

# ostov init: the door for a foreign project

## Context

A foreign project entering Ostov had to hand-craft policy.json and
baseline.json from README fragments — the gate was open, but the
threshold was high. v0.3 promised DX: one command that writes the
starter files.

## Decision

`ostov init` writes two files in the current directory:

- `ostov-policy.json` — a policy template with one fact rule and two
  graph rules. The fact rule carries an `EDIT-ME-` prefix as its
  condition: it holds trivially, so the first check is green, and the
  marker names the place to edit. The graph rules are real and useful
  from day one: acyclic dependencies and at most six levels.
- `ostov-baseline.json` — an empty baseline: no debts, a clean ratchet.

Init refuses to overwrite: if either file exists, it exits `2` and
  touches nothing — overwriting a human's decisions is not init's
  business. A second init in a dirty directory is an error, not a
  merge.

## Consequences

- The entry sequence for a project becomes: `ostov init`, edit the
  `EDIT-ME-` rule, `ostov extract <dune-file>...`,
  `ostov check ostov-policy.json <dune-file>... --baseline
  ostov-baseline.json`.
- The template is a valid policy on day one: init followed by check
  is green before any editing — a working start, not a red wall.
- The README gains the quickstart; the scenario exercises init in a
  fresh directory and verifies the refusal to overwrite.
