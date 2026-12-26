# 17 — Switch selection and retire old policy

- Status: outline
- Depends on: [16 · Suite assignment](16-suite-assignment.md)
- Shared context: [Measurements](README.md#which-dependencies-does-the-scanner-find) and [constraints](README.md#not-required-and-explicitly-avoided)

## Intended outcome

A contributor adds a conventional tool or site using its own files and ordinary registration. A reviewer can explain every expensive check. Removing obsolete parsers, mode conversions and duplicate inventories reduces the production code maintained for selection.

## User stories and requirements

The owner wants fewer rules to update and no silent gaps. Give reviewers a comparison using the same examples, source revisions, runner environments and measurement units. Keep proposed savings separate from observed execution and billing.

## Known design and assumptions

| Question | Baseline | Compare |
| --- | --- | --- |
| Is selection simpler to maintain? | [Original discovery](README.md#which-dependencies-does-the-scanner-find) at `4e74ed8fc` | Production lines and shared files touched to add a project |
| Did a required check disappear? | [Proven readers and policy](README.md#what-counts-as-a-correct-selection) from 15c, verified assignments from 16 | Compare both selectors against these expectations on identical edits. Check the observed results independently. |

Replay every example below locally with pinned inputs and fixtures. Record both selectors' answers and the independent expected work. For each provider route that changes, also verify representative hosted results on the same revision and record any unavailable evidence as pending. Several examples can share one run if the individual local checks establish the reasons. A Flyover viewer test edit alone can skip the simulated shell export. Losing that check on a viewer production edit blocks the switch. Daily publication remains separate. A historical comparison must never execute untrusted code with provider credentials.

| Exercise | Evidence to preserve |
| --- | --- |
| Root `install` and shipped `regions.json`, separately | Where installation and backup host tests respectively. A staging directory alone adds no RegionKit obligation. |
| Mosaic unit and production edits, separately | Site checks for both. Pages integration for production. Keep an independent Pages requirement on a mixed edit. |
| Reports test, worktree cleanup and a new bilingual tool | Whole affected groups, command contracts, setup, inventory read counts and no shared routing edit |
| Flyover example and ordinary native edit | Swift FlyoverTests, the Python validator tests and the TypeScript catalog tests. No new website requirement for an unrelated native change. |
| Viewer unit edit | Viewer units cover the loader. No simulated shell export required for this edit alone. |
| Viewer production edit, exporter edit and shell check edit, separately | Each requires the simulated shell export. A missing result blocks cutover. |
| Nested signing change and a private InstallerKit test, separately and together | Whole InstallerKit group. Both unsigned controllers for signing. No extra Architecture work through sibling modules. A private test alone leaves the HTML key unchanged. |
| [Installer catalog, site test and snapshot builder](15c-dependency-graph.md#deliverable) separately | Both consumers and a changed HTML key for the catalog. No snapshot or changed key for a private website test. Snapshot coverage and a new key for the builder. |
| [Ledger across revisions](15c-dependency-graph.md#4-walk-each-version-independently) | Every reported chain exists in one tree. Verify the separate edit and the merge-only chain. |
| Production edit to an already registered fourth site in isolation | Its own checks and one Pages integration suite. No installer snapshot without a renderer dependency. |
| Shared stylesheet adopted on main, then a separate private import removed since the common ancestor | Both require snapshots. Verify the web merge and use head bytes for keys. Withhold reuse without proof. Reject a raw import surviving on the merge. |
| Broken editor with the same local catalog | Installer-only build succeeds unchanged. Combined Pages assembly fails without exposing output. Neither invokes a regression suite. |
| Local and daily export of the same app | One registered capture per export. Retain artifact validation and keep regression tests in CI. Recheck ordinary `./test` with its default checks. |
| RegionKit conversion, normalized release, compiler input and shipped resource | Independent conversion, offline and native results for the applicable inputs |
| TLA+ case, guidance only, mixed change, rename, deletion, invalid declaration and unavailable history | Named checks, applicable skips, violations and explained widening |
| Reused merge, fresh retry, manual full, nightly and weekly records | Complete current-attempt evidence, correct revision, and historical audit compatibility |

## Questions and learning needed

List each remaining workaround by the behavior that requires it. Can a real supported consumer still invoke the previous path? Identify a blocking discrepancy before deleting any fallback. Use the [deferred app question](README.md#q-13) only if a new app change independently triggers it.

## Refinement trigger

Confirm the [15d decision](15d-module-inputs.md#decision) still holds through assignment. Repeat its shared resource, forbidden sibling, pre-boundary history and cold checkout cases against the actual commands and live cache. Include all retained enforcement and adapters in the [maintenance comparison](15d-module-inputs.md#how-will-we-know-it-got-smaller). Keep the original PR comparison as well.

After [16](16-suite-assignment.md#refinement-trigger), pin the final active selector and repeat the [15c replay](15c-dependency-graph.md#acceptance-and-verification) on the switch candidate. Apply the [same acceptance rule](README.md#what-counts-as-a-correct-selection) to original inputs, their successors and new differences. Demonstrate that the remaining fallback decisions work without the legacy scanner, including on mixed historical versions. Verify setup, installer HTML keys, both unsigned controllers, preview and audit consumers before removing their old dependencies. A missing requirement or an unprotected uncertainty blocks the switch. Accept an intentional difference when the tested boundary accounts for every real reader.

Use the [design rule](README.md#where-should-a-new-dependency-live) to review deletions. Remove the scanner, duplicate cache and setup discovery, unused adapters and any replaced project parsing once all callers have migrated. Check architecture, archives and selection before deleting a shared reader. Update [preview documentation](../../Tools/README.md#testing), preserve historical record readers and revise the [live cross-version tests](../../Tools/Testing/Selection/Tests/test_selection_ownership.py) alongside the switch.

For timing, record repeated local preview times and observed provider durations separately. Count changed shared files needed to add a project. Rehearse adding, building, testing and publishing it from the updated guide. Remove obsolete commands and duplicate instructions unless a named consumer still depends on them. Report all added and removed production logic, including work moved outside the baseline, tests and documentation separately. The net reduction required by 15d must survive assignment and cutover, including enforcement and setup. Separately compare the entire series against `4e74ed8fc`. If that wider measure grows, explain the cause and reassess with the owner before claiming success.

Require a local replay and representative hosted evidence for each changed provider route. Check that the ordinary full safety net remains scheduled for changed main. Treat unavailable runs as pending. Forbid switching on an unexplained omission, missing verifier result or invalid narrowing. Keep the old policy active until its replacement passes, then retire the affected code and compatibility scaffolding in focused commits. Remove comparison-only switches once verified. Preserve historical record readers.

If the new policy drops a required suite, restore full coverage first and revert the affected switch with its consumers. Preserve the failed comparison as a regression. A deployment retry cannot bypass freshness checks. A new hosted or live publishing experiment requires separate authorization.

## Requirement references

[US-01–04 and US-06–08](README.md#user-stories) use [R-02–04, R-21 and R-26–30](README.md#requirements) to measure and safely retire obsolete paths.

## Not required and explicitly avoided

[X-01–08](README.md#not-required-and-explicitly-avoided) apply. Preserve provider contracts and public URLs. Verify the [installer command change](README.md#q-23) against its revised contract. Do not remove a real obligation to meet a line count.

## Decisions and revisions

On December 22 the owner requested a simplification pass. Verification includes the next project addition and the actual size of the policy alongside test runtime.

## Resume point

The [15d outcome](15d-module-inputs.md#outcome) paused assignment and cutover. Revisit this outline only after the owner accepts a new design and [16](16-suite-assignment.md#refinement-trigger) verifies its assignments. Pin the comparison revisions and list deletion candidates and rollback commits before authorizing a switch.
