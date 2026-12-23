# 15 — Select affected modules

- Status: outline
- Depends on: [14 · Repository inventory](14-repository-inventory.md)
- Shared context: [Decision and guarantees](README.md#how-a-change-reaches-a-runner)

## Intended outcome

Changing a private Reports test runs the Reports test group. Changing a production library also selects its downstream consumers. A test that merely mentions a fake Gemfile cannot force developers to install Bundler. A tool that actually uses the gems must still get them.

## User stories and requirements

A developer adding a cross-module dependency should learn which rule applies at the point of change. When a shared input changes, the explanation must show its owning module, affected consumers and the evidence for each relationship.

## Known design and assumptions

[Today's scanner](../../Tools/CI/Sources/tool_consumers.py) follows possible reads down to individual files. Grouping them without fixing dependency direction would connect CI, Testing, InstallerKit and TLA in a cycle. Use the [boundary checks](13-module-boundaries.md#what-is-a-module) and [inventory](14-repository-inventory.md) to distinguish three roles.

| Edit | Proposed selection |
| --- | --- |
| Production module | Its suites, then the suites of modules that use it, directly or indirectly. Include tests that consume its outputs. |
| Private tests | The owning suite, including all cases in the affected language groups. A test importing a library does not make its production module depend on that library. |
| Shared support, fixture or generated input | All declared or manifest-backed consumers. Follow production dependencies only where the input affects a product. |

For example, [Reports imports CI](../../Tools/Reports/Sources/ci_cost_actions.py). Editing the imported library reaches Reports. Editing the [job catalog](../../Tools/CI/ci-validation-jobs.json) must reach Reports too, because [Reports reads that file](../../Tools/Reports/Sources/ci_cost_selection.py). CI must own the catalog for the same relationship to cover it. A private Reports test edit stops at Reports.

Use both sides of moves and the union of relevant trees. A cycle retains every member and downstream consumer. A missing owner widens selection and records the gap. An invalid declaration or a proven omission blocks validation. Adding a second edit can only add obligations. Retain explicit full runs, the sharded native bundles and each complete named model. No individual test filtering in affected selection.

Preserve special behavior through actual dependencies. If only main imports the edited stylesheet into InstallerKit, the explanation must still show that tree, the import and the native snapshot it requires. InstallerKit's forward input set drives the HTML cache, while the reverse lookup selects its site and native snapshot. Until imports across private site directories are reliably rejected, keep conservative handling of the [old cross-site example](README.md#when-one-site-changes-another).

## Questions and learning needed

Which dynamic accesses remain after 13? Which are safe to represent with a declaration, and which require broader validation? Use the real preview differences to answer. The current selector is comparison evidence only. A green result can still miss a consumer.

## Refinement trigger

[Phase 14](14-repository-inventory.md#measured-results) established the matched previews. Recreate the [Reports fixture](14-repository-inventory.md#review-and-design-decision) that looked like a production dependency. Pair it with a test that actually reads another module’s shared input. The first should stay local and the second must retain the real consumer.

Compare the new decision with the current decision for each tracked path and for mixed, deleted and moved inputs. Recreate the removed import and the main-only import in temporary Git histories. Compare reasons, groups, sites, setup, native bundles and model names. Classify differences as a deliberate broader suite, removal of a false dependency, or a defect.

A change to the Flyover example must retain all three readers. A change only to agent guidance must avoid product work unless a product actually reads it. Add a genuine cross-package reader, then deliberately hide it. The second case must block or widen. Never enable narrower selection on an unexplained difference.

## Requirement references

[US-01, US-03 and US-07](README.md#user-stories) depend on [R-02, R-03, R-22 and R-25](README.md#requirements) for traceable whole-suite selection.

## Not required and explicitly avoided

[X-01, X-03 and X-07](README.md#not-required-and-explicitly-avoided) apply. The decision contains no job names, scheduling preferences, live service calls or deployment permissions.

## Decisions and revisions

The owner accepted module-level granularity on December 22. Some additional inexpensive tests are acceptable. Explain any extra Mac work.

## Resume point

Establish an expected result independent of both selectors for the representative changes. Use it to refine migration and rollback. Implementation has not started.
