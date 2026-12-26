# Modeling state

## Which facts can coexist?

Make invalid states unrepresentable. Group values that must agree. Give mutually exclusive outcomes distinct representations that carry the data each requires. Derive flags from that choice. Keep facts that can change independently separate.

A one-time decision may need only a named result. For example, the [Python distribution planner](../../Tools/InstallerKit/Distribution/Sources/installer_distribution.py) selects a `Publication`, a `Retirement` or no action. Only publication carries a commit SHA. [Its tests](../../Tools/InstallerKit/Distribution/Tests/test_installer_distribution.py) can check that removing the last installable label from a same-repository PR selects retirement. If a scoped label remains, the planner can still publish that app.

When the response to an event depends on the current phase and readers have to reconstruct those phases from flags, missing values or callback order, make the state machine explicit. Prefer a clearer model even when it takes more lines.

Validate external inputs before relying on those guarantees. Where the language cannot enforce a constraint, check it when constructing the value and prevent later writes from breaking it. Keep missing, invalid and empty inputs distinct when they call for different actions.

## What happens when a case is added?

For decisions over a closed set of cases, make an omitted choice visible. For example, adding a [CI selection mode](../../Tools/CI/Sources/ci_changes.py) should force a decision about running native tests and allowing reuse. A catch-all answer can silently choose both.

Use exhaustive checks where the language supports them. Otherwise, a test can compare the cases covered by a decision table with the full set declared by the model. Keep the policy for unknown external inputs separate.

## Who can change the state?

Let the owner expose only legal transitions from the current state. A result can be valid yet belong to an obsolete request. Check that the request is still active before applying it.

When operations share a resource but finish independently, let each operation own its state and cleanup. For example, cancelling one wait on an observer should leave the observer and the other waits running.

## Can a test supply the facts directly?

Consider the [Ruby simulator registry](../../Tools/Environments/Sources/simulator_registry.rb). A saved device is gone and another has its name. Give the policy the [saved claim and current inventory](../../Tools/Environments/Tests/simulator_registry_test.rb). A fake that just reports a stale claim would bypass the comparison.

A deletion decision requires a device ID. A dedicated result or validated constructor could enforce that rule. The [ownership checks](../../Tools/AGENTS.md#mutations) still have to establish that this checkout may delete that device.

Exercise decisions and transitions with the relevant inputs and events. Keep [integration checks](test-design.md#where-do-the-cases-belong) for reading those inputs, applying the effects and handling real failures.
