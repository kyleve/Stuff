# Required test suites

[The comparison](../../README.md#comparing-affected-suites) can show how a change reaches a test without running that test. Use `--candidate-only` when investigating a reader independently of the current schedule.

[Targets](Sources/ci_targets.py) describes a single tree. Start with a changed file and follow its readers through products to whole suites. For example, the [catalog examples](../../InstallerKit/Website/Fixtures) feed the website tests and HTML renderer. Only the latter feeds the native snapshots. A test suite is the end of a path. Running a group's tests has no effect on the group's other products.

[AffectedModules](Sources/ci_affected.py) combines those answers per changed path. An import in the index can add a suite even after it disappears on disk. It cannot complete an import chain that only exists on disk. For unmerged files the comparison keeps resolved entries and requires full coverage.

The version 2 report separates the execution checkout from the evidence for each changed path.

| Field | What to check |
| --- | --- |
| `versions`, `execution` | Match roles to revisions. Look up current languages, browser projects, bundles, models and setup by group. Only a verified `fixture.sha256` can identify reusable HTML. |
| `comparisons[].proposed.reasons` | Follow a path to a suite. For `install`, the Where input list explains the copy. Each step names the source, rule and versions in which the whole route existed. |
| `also`, `joins`, `policy` within the proposal | Inspect other routes to the same suite, alternate paths into an intermediate target, and mandatory checks such as public command validation. Never join edges across versions. |
| `widen`, `violations` | Keep the named scope broad when inputs are uncertain. A violation blocks the proposal even when full coverage would run the suite. |
| `active.positive`, `only_active`, `only_proposed`, `additional_coverage` | Compare positive requirements before fallback. The last field expands proposed suites to checks missing from live assignments. Actual execution still needs separate verification. |

A violation or unavailable live comparison returns a nonzero exit status. Inspect `active.errors` for failures on the live side. A disagreement alone leaves the independent result unchanged.

The preview reads SwiftPM data only on a prepared Mac. It uses local parser dependencies to inspect historical bytes. A missing parser, dynamic load or unsafe input can require wider coverage. This is a comparison tool. It does not dispatch tests, prove that a job ran or authorize cache reuse.
