# The Ostov Philosophy

## The name

*Ostov* (остов) is the skeleton of a structure; in graph theory an *ostov*
is a spanning tree. The tool does exactly this: it builds the skeleton of a
system — a typed graph of relations — and checks that the frame has not
diverged from the declared architecture. The double meaning of the name is
the double meaning of the work: structure and relation.

## Seven principles

### 1. Ontology before tooling

There is no single "depends on". Code holds five distinct facts: an import,
a use of a name, a nominal implementation, a structural match, a call.
Every Ostov rule names the relations it reads; every extractor publishes a
manifest of what it can and cannot see. Blindness is a recorded fact, never
silence.

### 2. A verdict is a lattice, not a bit

A check that could not read its subject returns `Unknown`, and `Unknown`
never silently becomes a pass: the join of the lattice is worst-wins.
`Exempt` is a recorded decision with an owner, a reason and an expiry — not
the absence of a violation. Refutation and unknownness are different
states, and neither is sold as success.

### 3. Green is a checkable claim

Every pass carries a certificate: digests of the graph and the policy, a
topological order, the list of edges. Re-verification costs a linear number
of edges, without re-indexing. A promise without a certificate is an
opinion.

### 4. Sensitivity is proven

A check that rejects nothing checks nothing. Every Ostov rule must be able
to demonstrate its own sensitivity: the tool synthesizes a minimal violating
artifact and shows the rule fail. A negative control is a rule's right to
exist.

### 5. Decisions remember their author

Legalized debt is not a property of code; it is a decision of people. Its
record carries an owner, a reason and an expiry; when the term ends, the
debt returns from "allowed" to "violation". The memory of a decision is part
of the verdict, not a wish addressed to the process.

### 6. A verifier, not a methodology

Ostov does not set goals, assign owners or keep a project's decision
history — that is the layer of a methodology (math-coding). Ostov is a
verifier with compatible exit codes and an evidence format. The layers do
not replace each other: each has its own work.

### 7. Fractality

The project follows its own rules from day one: every core module has an
interface; the lattice laws are tested by tests that a control change
breaks; every architectural decision is an ADR; the project's own
architectural claims live in math-coding as claims with negative controls.
A tool that cannot check itself has no right to check others.

## Honest boundaries

Ostov does not promise semantic completeness: behavioral coupling
(initialization order, events over time) stays outside the static model —
and those boundaries will be named in extractor manifests, not hidden in
marketing. To promise "catches everything that breaks the architecture" is
to promise more than any static check can deliver; Ostov promises exactly
what it can do, and does it re-verifiably.

*Green is not "correct". Green is "exactly what was declared was checked,
freshly, sensitively and signed".*
