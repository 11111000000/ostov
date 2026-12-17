---
status: accepted
---

# Policy as data with a mandatory because

## Context

A rule that cannot explain itself is authority without a reason, and
a rule that does not name the relations it reads is silently blind:
when the extractor cannot see them, the rule must say `unknown`,
never `hold`. ADR 0004 fixed the manifests; this ADR fixes the rules
that read them.

## Decision

`lib/policy.ml` models a rule as data:

- a non-empty `name` and a non-empty `because` — the reason the rule
  exists travels with the rule, not in a comment;
- `relations` — the closed, non-empty set of relations the rule
  reads, without duplicates;
- `forbids` — a composable condition over one fact: a relation, a
  source or target prefix, and the compositions `all`, `any` and
  `not`.

`check manifest rule facts` joins two verdicts:

- blindness: a rule that reads a relation the manifest does not list
  is `unknown` — the rule cannot see its subject and never silently
  passes;
- violations: a fact inside the rule's relations that matches
  `forbids` is `refuted` and names the rule and the fact.

The worst-wins join keeps both honest: a blind rule that still found
a violation is `refuted` with both reasons.

## Consequences

- A predicate may only name relations the rule declares: a dead
  branch is an error, not a subtlety. Empty prefixes and empty
  `all`/`any` compositions are rejected too.
- The policy gives holds, refuted and unknown; the ratchet carries
  the exemptions. Layers, not duplication.
- A rule checker has exactly the shape `Facts.fact list -> Verdict.t`,
  so `Control.prove` can prove its sensitivity — law-tested.
- The wire schema for policy files arrives with the CLI that reads
  them; until then the module is law-tested data.
