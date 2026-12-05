---
name: tla-verify-protocol
description: Check proposed or implemented coordination protocols with PlusCal, TLA+, and TLC. Use for requested model checking, changes to a modeled protocol, or a design or implementation decision where exploring event orderings can settle a material safety or progress question. Skip routine Swift protocol, concurrency, and testing work without such a question.
---

# Verify a protocol with PlusCal and TLA+

Verify one narrow temporal claim, not an application. Treat TLC output as
evidence about the stated model, bounds, and assumptions. Never present it as
proof that the implementation is correct.

Read the repository and affected module instructions before modeling. In this
repository, use
[`Where/Specifications/TrackingReconciliation`](../../../Where/Specifications/TrackingReconciliation/README.md)
as the worked tooling and documentation reference. Do not copy its state
mapping into unrelated protocols.

## Establish the verification boundary

1. Read the design, relevant existing models, and available code, tests, and
   callers. Identify every participating entry point. Extend an existing
   model when it covers the question.
2. State one correctness question in plain language. Define its admission or
   linearization points, success and failure outcomes, repeated-call behavior,
   and treatment of work racing with shutdown or cancellation.
3. Record the design or source revision and files the model represents. List suspension
   points, locks, actor reentrancy, tasks, callbacks, persistence boundaries,
   and environment actions that can change ordering.
4. If a missing product decision changes the contract materially, stop and request direction.
   If the logic has no meaningful temporal behavior,
   explain why TLA+ is the wrong verification tool.

Read [`references/modeling-checklist.md`](references/modeling-checklist.md)
before authoring any model. Read only the relevant sections of
[`references/protocol-patterns.md`](references/protocol-patterns.md) for the
protocol family being checked.

## Build a traceable model

1. Map each variable and action to state and atomic boundaries in a correspondence
   table. Where code does not yet exist, cite the proposed design and mark each
   assumption the implementation must satisfy. Keep these distinct from observed behavior.
2. Preserve independently authoritative facts as separate variables. Do not
   collapse desired, persisted, in-flight, effective, and published state merely
   because the implementation calls all of them "state."
3. Make each action genuinely atomic. Split an async function at every await or
   callback boundary where another action can interleave.
4. Abstract data values into a small finite set while preserving identity,
   ordering, duplication, loss, and lifecycle facts relevant to the claim.
5. Model environment failures and late completions nondeterministically unless
   the production contract forbids them.

Use C-syntax PlusCal as the editable source for executable state-machine and
protocol actions. Keep mathematical helpers and checked safety/liveness
properties as TLA+ around the algorithm. Use raw TLA+ for a declarative or
refinement specification, or when expressing the source-faithful fairness in
PlusCal would distort the model; record that reason in the model README.

For PlusCal models:

- give every source atomicity boundary an explicit label;
- keep one atomic source action in one labelled step;
- use `||` when assignments must observe the same pre-state;
- map action-level fairness deliberately with `fair process` rather than
  applying global algorithm fairness;
- do not commit or edit the generated TLA+ translation.

## Define properties before judging the design

Define and check:

- `TypeOK` for every variable;
- safety invariants that express the requested correctness claim;
- deadlock freedom when a terminal deadlock is not the intended model shape;
- liveness only when progress matters, with every weak or strong fairness
  assumption tied to a real runtime guarantee;
- reachability for the non-empty, in-flight, closing, failure, and terminal
  states needed to make the properties non-vacuous.

Give important properties stable names that the model README, TLC output, and
code tests can cite.

## Challenge the model

1. Check a negative control or known-broken design against the same variables,
   bounds, and properties. Require it to fail for the expected reason.
2. Inspect the counterexample rather than accepting a nonzero TLC exit status.
   Fix the model only when the trace demonstrates a mapping error. Do not erase
   a production-faithful counterexample.
3. Check the current or candidate design with the same property definitions.
4. Exercise more than one small finite bound when the state space permits. If a
   claimed input dimension is fixed to one value, do not claim the model checked
   behavior in the other values.
5. Treat state explosion, timeout, uncovered actions, unexplained deadlocks, or
   fairness invented to make liveness pass as inconclusive.

## Make the check reproducible

Pin the TLC and Java versions and verify downloaded artifacts by checksum. Keep
tool caches and per-run state in ignored local build storage. Isolate concurrent
runs. Do not add TLA+ to root tool configuration, repository-wide policy, or CI
unless the user explicitly requests that adoption.

When repository mutation is authorized, follow the nearest existing placement
convention. In this repository, prefer a feature-level
`Specifications/<Concern>/` folder containing:

- a `.tla` module containing source-only embedded PlusCal, or an explicitly
  justified raw-TLA model;
- configurations for the relevant current, negative-control, and candidate
  designs;
- a `manifest.json` declaring `source` (`pluscal` or `tla`) and each TLC case's
  pass/fail expectation;
- a short README with the question, correspondence table, bounds, assumptions,
  exclusions, properties, results, and run command.

For models under `Where/Specifications/`, use `./tla-check --list` to confirm
discovery and run `./tla-check <Concern> ...` from the repository root.
The root script owns PlusCal translation, TLC/JDK download and pinning, isolated
run directories, and summary output. It translates a copy of the source and
retains the generated module under `.build/tla/runs/`. Never run `pcal.trans`
against a tracked model. Do not add per-spec `check` scripts or wire formal
checks into CI unless explicitly requested.

Do not force these exact filenames when the protocol needs a different model
shape.

## Translate evidence back to software

For a proposal, use each credible failure trace to revise or reject the design.
Carry the event sequence into the planned tests. Record which entry points,
atomic regions, retries, and callbacks the chosen design requires. Planning or
model checking alone does not authorize production or test edits.

During implementation, reconcile each proposed mapping with actual code,
including new ways actions can interleave. Update the model and rerun affected
cases before relying on the result. For each real counterexample, cite the
source timeline by file and line. Within authorized edits, reproduce the ordering
in a deterministic regression test using synchronization. Keep a known-broken
assertion explicit until the fix lands.

Report one verdict per checked design or implementation, naming which it covers.

- **Falsified** — TLC found a counterexample consistent with the design or source.
- **Verified for these model bounds and assumptions** — TLC exhausted the stated
  model with no error.
- **Inconclusive** — the mapping, contract, coverage, fairness, or state space
  was insufficient.

Include the exact configs and bounds, tool versions, generated/distinct-state
counts, assumptions and exclusions, counterexample or clean-run summary, and
links to the model and planned or implemented tests. Relevant design or source changes
invalidate the result until the mapping and model are checked again.
