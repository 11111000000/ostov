---
status: accepted
---

# The ratchet baseline: decision memory on disk

## Context

The ratchet module judges violations against a baseline, but the
baseline lived in the air: `ostov check` refuted every real
violation of every rule, and there was no way to record a decision
to tolerate one. ADR 0015 promised the baseline file format «when a
policy engine uses it in anger» — the gate now does.

## Decision

- **The policy as data.** A baseline file is
  `{"schema_version": 1, "entries": [...]}`; an entry carries
  `violation` (a strict fact object), `owner`, `reason` and an
  optional `expires` — a day number on the caller's clock. Decoding
  is strict: unknown fields, wrong versions and wrong shapes are
  named errors; the emptiness of `owner` and `reason` is left to
  `Ratchet.validate` — layering, not duplication.
- **`ostov check <policy> <dune>... --baseline <file>`** judges the
  gate's violations through the ratchet: a violation inside the
  baseline with a valid term is `exempt` and names the owner; a new
  violation and an expired term refute. Without `--baseline` the
  baseline is empty — the same path, no special case.
- **A passing run shrinks the baseline in place**, dropping entries
  whose violations were fixed; a refuted run never writes. `--now N`
  overrides the caller's clock in days — expiry becomes
  reproducible.
- Policy gains `violating_facts`: the facts a rule matches, blind or
  not — blindness changes the verdict, not the list.

## Consequences

- Exemption becomes visible: the report renders `exempt` with the
  owner and the reason, and the exit code stays `0` — a recorded
  decision passes, exactly like `holds`.
- A fixed debt disappears from the baseline automatically; an
  expired one returns to violation while its record remains, per
  ADR 0012.
- The baseline carries violations, not rule attributions — a fact is
  a violation of whatever rule forbids it.
- The scenario ratifies a real violation of the project's own
  dependencies, shows the exempt verdict, and watches the shrink
  drop a fixed entry.
