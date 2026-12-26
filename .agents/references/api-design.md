# API design

Scale the design to the complexity of the decision and the consequences of getting it wrong. A simple script can stay a few straight-line steps. A function with clearly named arguments is often enough.
Before adding a type, interface or layer, identify the mistake it prevents or the work it removes from callers. If neither is clear, leave it out.

## What does the operation need?

Separate observations, decisions and effects. That can be as simple as reading input, calling a function and printing its result.

| Need | Approach | Example |
| --- | --- | --- |
| Decide from known facts | Pass the values directly. | [`documentation_path`](../../Tools/CI/Sources/ci_paths.py) takes the path and any inferred scope. The caller chooses which Git revisions to read. |
| Perform a straightforward operation | Call the system directly. | [`Repository.root`](../../Tools/repository.rb) checks the filesystem. [Temporary directories](../../Tools/Tests/repository_test.rb) exercise real files and symlinks. |
| Vary behavior between callers or control timing and failures | Inject the specific operation. | [CircleCI polling](../../Tools/Shared/CircleCI/Sources/circleci_pipeline.py) takes a lookup function, a clock and a sleep function. A single lookup result would hide changes between polls. |

## Who chooses the dependencies?

**Inject dependencies down. The code under test should not know it is under test.** Choose live or controlled implementations where you assemble the app, command or session. Pass each consumer just the values or operations it needs through the same interface in both cases.

Let the owner of a shared resource create it once per lifetime and arrange cleanup. Keep replacements local to the instance so two sessions can run side by side with different clocks or connections. Avoid global overrides.

Test factories can assemble these dependencies. Keep required safeguards such as [preventing crash reporting under XCTest](../../Apple/Apps/Where/WhereCrashReporting/AGENTS.md#scope-and-invariants) at the integration boundary. A consumer should never check a test flag, inspect the runner or recognize a fake to change its behavior. See [test harnesses](test-design.md#what-should-the-harness-control).

## What must the caller distinguish?

Carry the strongest existing domain type through APIs and helpers. Unwrap it only at system, storage or wire boundaries. Name roles that are easy to swap. In [installer distribution](../../Tools/InstallerKit/Distribution/Tests/test_installer_distribution.py), both the controller SHA and the PR head SHA can be valid. Publishing a PR build requires its head SHA.

Use a named value when callers would otherwise have to remember which fields belong together. Create identity with the entity. If an external identity is missing, keep that absence explicit.

Require an explicit choice when a default could change the decision. Defaulting missing evidence to an empty list can make a failed read look like proof that nothing changed.

Keep snapshots independent of later mutations. Freezing an outer record can still leave it sharing a mutable list with its source. Keep live mutable state with its owner.

## Who can recover?

Preserve the original failure until a caller has enough context to choose a recovery. Represent [distinct outcomes](modeling-state.md) when they permit different next steps. In [Ruby file transactions](../../Tools/Shared/FileTransaction/Sources/file_transaction.rb), a failed rollback needs recovery, while a backup cleanup failure means the new files are already committed.

Expose failure or an explicit degraded result. Format user-facing diagnostics at the command or UI boundary and follow local redaction rules. Preserving an exception internally does not make its text safe to print.

## Which readers depend on the format?

Keep persisted and wire formats stable across internal renames. Identify which versions must read each other's data and follow the owner's migration policy. Check compatibility against an existing example. A round trip through a writer and reader that changed together can miss a break.
