# Swift Module Audit Report

**Date:** November 30, 2026 (America/New_York)
**Reviewed source:** `1de847312`, fetched from `origin/main`.
**Prior audit:** November 23, 2026, source `acdae322d90287f1a0bd26319053102c9d4a9cd5`, merged in [PR #562](https://github.com/kyleve/Stuff/pull/562) on November 24 (UTC).

[Linear’s Stuff team](https://linear.app/kve/team/STU/all) owns actionable work under [BACKLOG.md](BACKLOG.md).
This report records bounded verification and inventory, not a second backlog.

## Access and coverage

The pinned Linear CLI authenticated workspace `kve` and team `STU`.
Both the all-assignee/all-state list and paginated API including archived issues returned **358 issues**.
Descriptions and comments were retrieved; every comment connection was complete.
There were **no Triage submissions**. States were 156 Backlog, 23 In Review, 2 Todo, 1 In Progress and 176 Done.
No unfinished matching audit PR was open. This pass used an isolated worktree from current main.

All 182 open records were screened by area, title and cited filenames against the change window; 125 cite files changed in that window.
Detailed checks concentrated on merged ownership/extraction/arrival work, catalog evidence, launch authorization and representative existing defects.
This is a bounded static pass, not fresh acceptance verification for every issue or a full review of the 1,589-file historical diff.
Unchanged source retains prior evidence without renewing runtime verification dates.
Completed and archived descriptions were included in duplicate screening. No supported new finding required filing.

## Linear reconciliation

Current descriptions were read immediately before each write. Evidence was appended and saved results inspected.
Human priorities, states, labels, requests and original attribution were preserved.

- [STU-350](https://linear.app/kve/issue/STU-350): #578 merged November 28. Destination-owned observables landed; recorded simulator checks and remaining interactive verification are distinguished.
- [STU-352](https://linear.app/kve/issue/STU-352): #593 merged November 28. The plan explicitly keeps physical-device Siri/Shortcuts verification open at the maintainer’s request.
- [STU-354](https://linear.app/kve/issue/STU-354): #624 merged November 30. Arrival controls and delivery implementation landed; actual travel wake/delivery remains field validation.
- [STU-243](https://linear.app/kve/issue/STU-243): catalog counts refreshed to 1,064 keys, 845 without nonempty comments.
- [STU-8](https://linear.app/kve/issue/STU-8): placeholder evidence moved from deleted ContentView.swift to BroadwayCatalogHome in BroadwayApp.swift.
- [STU-197](https://linear.app/kve/issue/STU-197): the opt-in arrival alert does not resolve the three existing enabled-by-default launch authorization paths.
- [STU-239](https://linear.app/kve/issue/STU-239): raw `region.other` lookup still exists at RegionCatalog.swift:207 after the hierarchy work.

**0 created, 7 materially updated, 0 closed.** State totals are unchanged.
No visual, interaction or device requirement was closed from static evidence.

## Area findings and verified-clean scope

| Area | Bounded result |
|---|---|
| Repository and tools (33 open) | 96 focused CI, selection, change-count and shard tests passed. Registered artwork selection remains [STU-345](https://linear.app/kve/issue/STU-345). Documentation and plan changes are included in historical screening. |
| Where (96 open) | Region hierarchy, onboarding artwork, Locations behavior, ownership and arrival changes dominate the window. The issue updates above correct current evidence. Primary-region replacement and manual-entry preservation already have [STU-356](https://linear.app/kve/issue/STU-356) through [STU-360](https://linear.app/kve/issue/STU-360); no duplicates filed. `clearManualDay(s)` still combines manual deletion and correction reset. |
| Broadway (8 open) | Placeholder catalog, absent root context and nested observer TODO remain. [STU-8](https://linear.app/kve/issue/STU-8) now names the extracted placeholder. Stylesheet cache still documents missing memory-pressure eviction ([STU-6](https://linear.app/kve/issue/STU-6)). |
| CreditKit (1 open) | Source/test contents unchanged; slug validation retains prior evidence ([STU-9](https://linear.app/kve/issue/STU-9)). |
| Flyover (5 open) | Child extraction and arrival-related capture filtering shipped. Browser interactions were not rerun; [STU-10](https://linear.app/kve/issue/STU-10) and [STU-13](https://linear.app/kve/issue/STU-13) remain open. |
| Inspector (4 open) | Extracted table/row presentation does not establish fetch-error or image correctness. Existing [STU-20](https://linear.app/kve/issue/STU-20) and [STU-23](https://linear.app/kve/issue/STU-23) retain their verification limits. |
| JournalKit (2 open) | Source/test contents unchanged. The concurrent append test still suppresses append errors ([STU-25](https://linear.app/kve/issue/STU-25)); durability evidence remains [STU-26](https://linear.app/kve/issue/STU-26). |
| LifecycleKit (1 open) | Formatting and closure changes do not establish duplicate-ID trap coverage ([STU-27](https://linear.app/kve/issue/STU-27)). |
| Periscope (18 open) | Presentation extraction and formatting do not establish persistence fixes. SpanTreeModel still uses distantFuture for open spans ([STU-41](https://linear.app/kve/issue/STU-41)). |
| SnapshotKit / SnapshotKitTesting (14 open) | Named capture subjects and formatting do not establish remaining capture/annotation requirements. [STU-122](https://linear.app/kve/issue/STU-122) retains last week’s WebKit evidence; no new measurements were made. |

“Verified clean” applies only to executed checks, inventory, local report links and unchanged-source comparisons.
It does not mean an area has no defects. Open counts use area labels; multi-area issues can appear in more than one row.

## Changes since the prior audit

GitHub returned 34 merged PRs since November 23, including the nested InstallerKitUI pilot #594 incorporated by #593.
Screening covered PR descriptions, source change scope and related backlog evidence. No unmerged proposal is treated as delivered.

| PR | Change screened | Merge date (UTC) |
|---|---|---|
| [#561](https://github.com/kyleve/Stuff/pull/561) | docs(review): probe superseded Pages retries | 2026-11-24 |
| [#562](https://github.com/kyleve/Stuff/pull/562) | docs: refresh November 23 Linear backlog audit | 2026-11-24 |
| [#565](https://github.com/kyleve/Stuff/pull/565) | fix(where): open App Updates from the data lockout | 2026-11-25 |
| [#566](https://github.com/kyleve/Stuff/pull/566) | feat(where): explain data compatibility lockouts | 2026-11-25 |
| [#567](https://github.com/kyleve/Stuff/pull/567) | docs(agents): encourage visual comparisons in chat | 2026-11-25 |
| [#560](https://github.com/kyleve/Stuff/pull/560) | docs(where): plan US and Canadian region updates | 2026-11-26 |
| [#563](https://github.com/kyleve/Stuff/pull/563) | Add Canadian provinces and territories and refresh North American boundaries | 2026-11-26 |
| [#568](https://github.com/kyleve/Stuff/pull/568) | fix(tooling): prefer pinned tools during worktree setup | 2026-11-26 |
| [#572](https://github.com/kyleve/Stuff/pull/572) | fix(where): show an empty Locations detail pane | 2026-11-27 |
| [#576](https://github.com/kyleve/Stuff/pull/576) | docs(ui): define SwiftUI child view extraction thresholds | 2026-11-27 |
| [#569](https://github.com/kyleve/Stuff/pull/569) | feat(where): browse primary regions by country | 2026-11-27 |
| [#582](https://github.com/kyleve/Stuff/pull/582) | fix(where): share the Locations and Your Year backdrop | 2026-11-27 |
| [#583](https://github.com/kyleve/Stuff/pull/583) | feat(tooling): summarize PR changes by category | 2026-11-27 |
| [#581](https://github.com/kyleve/Stuff/pull/581) | fix(where): move Estimated Time within the Your Year timeline | 2026-11-27 |
| [#584](https://github.com/kyleve/Stuff/pull/584) | fix(ci): keep Linear CLI out of CI dependencies | 2026-11-27 |
| [#586](https://github.com/kyleve/Stuff/pull/586) | perf(ci): trim the Web Checks tool and browser setup | 2026-11-27 |
| [#587](https://github.com/kyleve/Stuff/pull/587) | docs(swift): preserve value semantics in data structs | 2026-11-28 |
| [#588](https://github.com/kyleve/Stuff/pull/588) | fix(where): carry the Locations paper through the compact calendar zoom | 2026-11-28 |
| [#578](https://github.com/kyleve/Stuff/pull/578) | refactor(where): tie observable models to their views | 2026-11-28 |
| [#585](https://github.com/kyleve/Stuff/pull/585) | feat(where): animate Locations calendar selection | 2026-11-28 |
| [#590](https://github.com/kyleve/Stuff/pull/590) | style(swift): expand enum cases and observable host closures | 2026-11-28 |
| [#589](https://github.com/kyleve/Stuff/pull/589) | refactor(ui): name presentation lifetimes and repeatable events | 2026-11-28 |
| [#591](https://github.com/kyleve/Stuff/pull/591) | fix(where): match the Locations selection outline to the region color | 2026-11-28 |
| [#592](https://github.com/kyleve/Stuff/pull/592) | fix(where): show estimates only for saved regions | 2026-11-28 |
| [#594](https://github.com/kyleve/Stuff/pull/594) | refactor(installer): extract update page controls and sections | 2026-11-28 |
| [#593](https://github.com/kyleve/Stuff/pull/593) | refactor(ui): apply SwiftUI child-view extraction across the repository | 2026-11-28 |
| [#619](https://github.com/kyleve/Stuff/pull/619) | docs(ui): clarify whole-button extraction and confirmation ownership | 2026-11-28 |
| [#620](https://github.com/kyleve/Stuff/pull/620) | fix(where): keep Locations card and calendar selection in sync | 2026-11-28 |
| [#622](https://github.com/kyleve/Stuff/pull/622) | fix(where): size Locations panes to the Duo fold | 2026-11-29 |
| [#623](https://github.com/kyleve/Stuff/pull/623) | test: remove redundant assertions and verify splash accessibility | 2026-11-29 |
| [#418](https://github.com/kyleve/Stuff/pull/418) | feat(WhereUI): redesign onboarding with passport artwork | 2026-11-29 |
| [#625](https://github.com/kyleve/Stuff/pull/625) | feat(onboarding): print locale-based region outlines throughout setup | 2026-11-29 |
| [#628](https://github.com/kyleve/Stuff/pull/628) | docs(agents): remove plain-language guidance | 2026-11-29 |
| [#624](https://github.com/kyleve/Stuff/pull/624) | feat(where): welcome travelers after confirmed regional stops | 2026-11-30 |

## Module inventory

Counts cover tracked Swift files under each documented leaf’s Sources, Tests and SnapshotTests directories.
Test/support counts include image-suite files and are not executed test counts. Every leaf has README and AGENTS documents.
Comparison is against the prior audit source; documentation and image changes are separate.

| Module | Source | Test/support | Image suite | Source/test comparison |
|---|---:|---:|---:|---|
| [BroadwayCatalog](Shared/Broadway/BroadwayCatalog/README.md) | 1 | 1 | 0 | Changed; bounded screening |
| [BroadwayCore](Shared/Broadway/BroadwayCore/README.md) | 23 | 15 | 0 | Changed; bounded screening |
| [BroadwayUI](Shared/Broadway/BroadwayUI/README.md) | 9 | 5 | 0 | Changed; bounded screening |
| [CreditKit](Shared/CreditKit/README.md) | 2 | 3 | 0 | Unchanged |
| [Flyover](Shared/Flyover/README.md) | 61 | 22 | 1 | Changed; bounded screening |
| [Inspector](Shared/Inspector/README.md) | 31 | 16 | 1 | Changed; bounded screening |
| [InstallerKit](Shared/InstallerKit/README.md) | 10 | 11 | 0 | Changed; bounded screening |
| [InstallerKitUI](Shared/InstallerKitUI/README.md) | 32 | 13 | 5 | Changed; bounded screening |
| [JournalKit](Shared/JournalKit/README.md) | 2 | 3 | 0 | Unchanged |
| [LifecycleKit](Shared/LifecycleKit/README.md) | 8 | 10 | 0 | Changed; bounded screening |
| [LifecycleKitUI](Shared/LifecycleKitUI/README.md) | 6 | 4 | 0 | Changed; bounded screening |
| [PeriscopeCore](Shared/Periscope/PeriscopeCore/README.md) | 53 | 49 | 0 | Changed; bounded screening |
| [PeriscopeMacros](Shared/Periscope/PeriscopeMacros/README.md) | 6 | 4 | 0 | Changed; bounded screening |
| [PeriscopeTools](Shared/Periscope/PeriscopeTools/README.md) | 33 | 28 | 1 | Changed; bounded screening |
| [PeriscopeUI](Shared/Periscope/PeriscopeUI/README.md) | 1 | 2 | 0 | Unchanged |
| [SnapshotKit](Shared/SnapshotKit/README.md) | 17 | 13 | 0 | Changed; bounded screening |
| [SnapshotKitTesting](Shared/SnapshotKitTesting/README.md) | 33 | 35 | 0 | Changed; bounded screening |
| [StuffTestHost](Shared/StuffTestHost/README.md) | 2 | 0 | 0 | Unchanged |
| [TestHostSupport](Shared/TestHostSupport/README.md) | 2 | 0 | 0 | Changed; bounded screening |
| [RegionKit](Where/RegionKit/README.md) | 17 | 14 | 0 | Changed; bounded screening |
| [RegionViewer](Where/RegionViewer/README.md) | 1 | 0 | 0 | Changed; bounded screening |
| [Where](Where/Where/README.md) | 9 | 6 | 0 | Changed; bounded screening |
| [WhereCore](Where/WhereCore/README.md) | 191 | 137 | 0 | Changed; bounded screening |
| [WhereCrashReporting](Where/WhereCrashReporting/README.md) | 3 | 2 | 0 | Unchanged |
| [WhereIntents](Where/WhereIntents/README.md) | 15 | 9 | 0 | Changed; bounded screening |
| [WhereShareExtension](Where/WhereShareExtension/README.md) | 6 | 0 | 0 | Changed; bounded screening |
| [WhereUI](Where/WhereUI/README.md) | 478 | 246 | 72 | Changed; bounded screening |
| [WhereWidgets](Where/WhereWidgets/README.md) | 10 | 0 | 0 | Changed; bounded screening |

**Totals:** 28 leaf modules, 1,062 source files, 648 test/support files and 80 leaf image suites.
Prior counts were 952 / 554 / 72. Tools adds one image suite.
There are **970 reference snapshot PNGs**, not capture executions.
The shard plan validates **81 suites**: 25 / 24 / 24 planned, plus 8 intake suites.

## Cross-cutting themes

- Source extraction moves evidence without necessarily resolving the underlying issue.
- Merged implementations require acceptance reconciliation; physical and interactive checks remain distinct.
- Arrival opt-in and the older launch notification defaults have different authorization paths.
- Data-preservation requirements already tracked in Linear remain relevant after presentation redesigns.
- Broad source churn makes filename screening useful but insufficient for complete acceptance verification.

## Checks and limits

Host: macOS, Xcode 27.2 (27B52). This PR changes only the audit report.

- `PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=Tools/Tests python3 -m unittest test_ci_changes test_ci_workflows test_test_selection test_pr_change_counts test_snapshot_shards`: **96 passed**.
- `./snapshot-shards check`: passed, 81 suites including eight intake suites.
- Pinned Ruby 3.4.10 executing `./sync-agents --check`: passed, 57 instruction files and 13 owned skills. Absent external skills and Claude links were allowed and their layout checks skipped.
- Tracked module inventory, local report links and complete report diff checked before publication; `git diff --check` passed.

No `./test`, architecture execution, SwiftFormat, simulator capture, rendered-image review, browser walkthrough, physical device, VoiceOver, CloudKit or performance run was performed for this documentation-only change.
Historical PR and plan test records are attributed evidence, not fresh runs.
The Linear CLI installation reported seven npm advisories (three moderate, four high); applicability was not investigated and no dependency versions changed.
Automatic approval review declined persistent `mise trust`; the guidance check succeeded by invoking the installed pinned Ruby directly without changing trust policy.
There is no Linear access blocker. The remaining limitation is bounded static and historical-evidence coverage.
