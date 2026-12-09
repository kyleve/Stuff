# Swift Module Audit Report

**Date:** December 7, 2026 (America/Los_Angeles)
**Reviewed source:** `5529aea29de610aa824ffeaaadd83711569f5a34`, fetched from `origin/main`.
**Prior completed audit:** November 30, 2026, source `1de847312`, [PR #630](https://github.com/kyleve/Stuff/pull/630).
**Continuation:** [PR #634](https://github.com/kyleve/Stuff/pull/634)'s December 2 source-only pass stopped at `d3decb79d` with unavailable Linear credentials. This pass resumes the November 30 backlog boundary in an isolated worktree and merges current main into that existing PR.

[Linear’s Stuff team](https://linear.app/kve/team/STU/all) owns actionable work under [BACKLOG.md](BACKLOG.md).
This report records bounded verification and inventory, not a second backlog.

## Access and coverage

The pinned CLI verified STU access through macOS Keychain. The sandboxed attempt could not read the credential; the authorized host invocation succeeded.
The explicit all-assignee/all-state list and paginated API including archives both returned **369 unique issues**. All retrieved comment connections were complete.
There were **no Triage submissions**. Initial states were 159 Backlog, 27 In Review, 6 Todo, 1 In Progress and 176 Done.
After the verified closure below, there are **192 open issues** and 177 Done; Backlog is 158. Other states are unchanged.

All 193 initially open records were screened by area, title and cited filenames against the 630-file change window; 105 cite changed filenames.
Detailed source checks concentrated on native package configuration, device attribution, catalog counts, calendar follow-up evidence and representative retained defects.
This is a bounded static pass, not fresh acceptance verification of every open issue or a complete review of every historical diff.
Completed and archived descriptions were available for duplicate screening; no supported new finding required filing.
Unchanged-source comparisons preserve earlier evidence without renewing runtime verification dates.

## Linear reconciliation

Current issues and comments were read immediately before writes and saved results inspected. Linear normalized Markdown link and emphasis syntax.
Human priorities, labels, descriptions, corrections and attribution were preserved. Only STU-148 changed state.

- **Closed [STU-148](https://linear.app/kve/issue/STU-148):** #638 and #651, merged December 4, deliver native package targets, subproject manifests, shared geometry resources and direct-import enforcement. Current configuration matches the requested migration. Their full-suite, resource and dependency checks are historical validation, not fresh runs.
- **Updated [STU-337](https://linear.app/kve/issue/STU-337):** #573, #575 and #577 merged December 2. Backup format is now 11 and the plan records shared-data version 5. Implementation is complete; the owner-deferred two-device CloudKit and schema rollout checks keep acceptance open.
- **Updated [STU-221](https://linear.app/kve/issue/STU-221):** model-based naming supersedes the generic-name-only evidence, but does not implement the separately proposed user-assigned-device-name entitlement.
- **Updated [STU-338](https://linear.app/kve/issue/STU-338):** #660 merged December 5 with calendar interaction fixes. Its historical interaction/snapshot checks do not provide new matched performance measurements or physical touch verification.
- **Updated [STU-243](https://linear.app/kve/issue/STU-243):** WhereUI now has 1,048 catalog keys, 840 without comments. These are module-local counts; extracted presentation catalogs mean a decrease does not prove translator-context work is complete.

**0 created, 4 open issues materially updated, 1 closed with evidence.** No visual, interaction or physical-device acceptance requirement was closed from static evidence.

## Area findings and verified-clean scope

Counts below are initial open counts by label; multi-area issues may appear more than once.

| Area | Bounded result |
| --- | --- |
| Repository (37) | Native-package migration reconciled in STU-148. Focused host checks pass. Other proposals, including dynamic SnapshotKitTesting linkage, retain their separate scope and historical conditions. |
| Where (102) | Device attribution and calendar follow-ups reconciled above. Two new extension-safe modules move UI and catalog ownership. The existing [STU-356](https://linear.app/kve/issue/STU-356)–[STU-360](https://linear.app/kve/issue/STU-360) preservation requirements remain open; manual-day clearing still reaches the existing store clear operation. |
| Broadway (8) | Swift source/test content unchanged. The memory-pressure eviction TODO remains at BStylesheets.swift:90 ([STU-6](https://linear.app/kve/issue/STU-6)). BroadwayCatalogTests remains hosted by the catalog app under Apps/Project.swift; no hosting issue was closed. |
| CreditKit (1) | Swift source/test content unchanged; [STU-9](https://linear.app/kve/issue/STU-9) retains prior evidence. |
| Flyover (5) | Swift source/test content unchanged. Browser interaction requirements remain unverified. |
| Inspector (4) | #660 keys the detail navigation stack by selection, retiring old source actions. This does not establish existing fetch-error or image requirements such as [STU-23](https://linear.app/kve/issue/STU-23). |
| JournalKit (2) | Swift source/test content unchanged; durability and concurrent-append requirements retain prior evidence. |
| LifecycleKit (1) | Swift source/test content unchanged; duplicate-ID trap coverage remains [STU-27](https://linear.app/kve/issue/STU-27). |
| Periscope (19) | The snapshot change updates a manifest reference. SpanTreeModel still uses distantFuture for open spans at line 218 ([STU-41](https://linear.app/kve/issue/STU-41)). |
| SnapshotKit / SnapshotKitTesting (14) | Source changes update environment-pin documentation; existing runtime and image acceptance remains open. No new capture measurement. |

“Verified clean” applies only to executed checks, inventory, local report links and unchanged-source comparisons. It does not mean an area has no defects.
Existing module documentation describes the package and extension split and device contracts; no further module-documentation correction was established.

## Changes since the previous audit

The range `1de847312..5529aea29` contains 32 first-parent merged PRs and 630 changed files.
Screening used merge metadata, PR summaries, source scope and related issue evidence; detailed source review was selective as described above.
#624 was already included in the previous cutoff. Mr Review's merged plan and CI groundwork do not establish delivery of its open implementation PRs.

| PR | Change screened | Merge date (UTC) |
| --- | --- | --- |
| [#631](https://github.com/kyleve/Stuff/pull/631) | ci(snapshot): assign eight intake suites to planned shards | 2026-11-30 |
| [#629](https://github.com/kyleve/Stuff/pull/629) | docs(review): probe selection changes before mounting | 2026-11-30 |
| [#630](https://github.com/kyleve/Stuff/pull/630) | docs: refresh November 30 Linear backlog audit | 2026-11-30 |
| [#547](https://github.com/kyleve/Stuff/pull/547) | docs(plans): plan device names and action attribution in Where | 2026-11-30 |
| [#632](https://github.com/kyleve/Stuff/pull/632) | feat(where): suggest visited and planned stay destinations | 2026-11-30 |
| [#633](https://github.com/kyleve/Stuff/pull/633) | feat(where): show record progress during backup restore | 2026-12-01 |
| [#636](https://github.com/kyleve/Stuff/pull/636) | feat(where): configure flight banners and group Resolve by month | 2026-12-02 |
| [#573](https://github.com/kyleve/Stuff/pull/573) | feat(where): retain GPS capture and correction devices | 2026-12-02 |
| [#635](https://github.com/kyleve/Stuff/pull/635) | docs: check simpler designs in planning and code review | 2026-12-02 |
| [#575](https://github.com/kyleve/Stuff/pull/575) | feat(where): name installations by their hardware model | 2026-12-02 |
| [#577](https://github.com/kyleve/Stuff/pull/577) | feat(where): attribute saved actions to their authoring device | 2026-12-02 |
| [#642](https://github.com/kyleve/Stuff/pull/642) | docs: explain design decisions in plans, PR summaries and code comments | 2026-12-03 |
| [#644](https://github.com/kyleve/Stuff/pull/644) | docs: explain when module decisions apply and when to revisit them | 2026-12-03 |
| [#643](https://github.com/kyleve/Stuff/pull/643) | fix(ci): use the official Apple Silicon mise build | 2026-12-03 |
| [#645](https://github.com/kyleve/Stuff/pull/645) | docs(plans): explain what shipped across all 29 plan directories | 2026-12-03 |
| [#646](https://github.com/kyleve/Stuff/pull/646) | fix(installer): resolve native Xcode signing paths | 2026-12-03 |
| [#649](https://github.com/kyleve/Stuff/pull/649) | fix(ci): restore Homebrew mise on CircleCI | 2026-12-03 |
| [#638](https://github.com/kyleve/Stuff/pull/638) | perf(where): shrink icons and embed RegionKit once | 2026-12-04 |
| [#639](https://github.com/kyleve/Stuff/pull/639) | perf(where): remove app UI from the widget and share extensions | 2026-12-04 |
| [#648](https://github.com/kyleve/Stuff/pull/648) | ci(installer): check archive handoff on relevant PRs | 2026-12-04 |
| [#650](https://github.com/kyleve/Stuff/pull/650) | refactor(installer): remove legacy Xcode layout detection | 2026-12-04 |
| [#651](https://github.com/kyleve/Stuff/pull/651) | codex/explicit project dependencies | 2026-12-04 |
| [#652](https://github.com/kyleve/Stuff/pull/652) | refactor(test): remove the package resource path override | 2026-12-04 |
| [#653](https://github.com/kyleve/Stuff/pull/653) | fix(where): keep Capture’s privacy manifest in its framework | 2026-12-05 |
| [#654](https://github.com/kyleve/Stuff/pull/654) | fix(ci): explain CircleCI archive timeouts in GitHub Actions | 2026-12-05 |
| [#661](https://github.com/kyleve/Stuff/pull/661) | docs(planning): use TLA+ selectively from design through execution | 2026-12-05 |
| [#660](https://github.com/kyleve/Stuff/pull/660) | fix(Where): keep calendar zoom responsive and shared UI state in sync | 2026-12-05 |
| [#662](https://github.com/kyleve/Stuff/pull/662) | docs(ui): avoid timeout-based transition recovery | 2026-12-05 |
| [#666](https://github.com/kyleve/Stuff/pull/666) | ci: treat files under Plans/ as documentation | 2026-12-06 |
| [#665](https://github.com/kyleve/Stuff/pull/665) | docs(planning): design Mr Review for iOS and Mac Catalyst | 2026-12-07 |
| [#670](https://github.com/kyleve/Stuff/pull/670) | ci: prepare focused test selection for Mr Review | 2026-12-07 |
| [#674](https://github.com/kyleve/Stuff/pull/674) | docs(planning): review readability before verifying the revised design | 2026-12-07 |

## Module inventory

Counts cover tracked Swift files in documented production leaf Sources, Tests and SnapshotTests directories.
Test/support includes image-suite files; these are file counts, not executed tests. Every leaf has README and AGENTS documents.
Comparison is against November 30. Changed means source/test content changed, not full acceptance re-verification.

| Module | Source | Test/support | Image suite | Source/test comparison |
| --- | ---: | ---: | ---: | --- |
| [BroadwayCatalog](Shared/Broadway/BroadwayCatalog/README.md) | 1 | 1 | 0 | Unchanged |
| [BroadwayCore](Shared/Broadway/BroadwayCore/README.md) | 23 | 15 | 0 | Unchanged |
| [BroadwayUI](Shared/Broadway/BroadwayUI/README.md) | 9 | 5 | 0 | Unchanged |
| [CreditKit](Shared/CreditKit/README.md) | 2 | 3 | 0 | Unchanged |
| [Flyover](Shared/Flyover/README.md) | 61 | 22 | 1 | Unchanged |
| [Inspector](Shared/Inspector/README.md) | 31 | 16 | 1 | Changed; bounded screening |
| [InstallerKit](Shared/InstallerKit/README.md) | 10 | 11 | 0 | Unchanged |
| [InstallerKitUI](Shared/InstallerKitUI/README.md) | 32 | 13 | 5 | Unchanged |
| [JournalKit](Shared/JournalKit/README.md) | 2 | 3 | 0 | Unchanged |
| [LifecycleKit](Shared/LifecycleKit/README.md) | 8 | 10 | 0 | Unchanged |
| [LifecycleKitUI](Shared/LifecycleKitUI/README.md) | 6 | 4 | 0 | Unchanged |
| [PeriscopeCore](Shared/Periscope/PeriscopeCore/README.md) | 53 | 49 | 0 | Unchanged |
| [PeriscopeMacros](Shared/Periscope/PeriscopeMacros/README.md) | 6 | 4 | 0 | Unchanged |
| [PeriscopeTools](Shared/Periscope/PeriscopeTools/README.md) | 33 | 28 | 1 | Changed; bounded screening |
| [PeriscopeUI](Shared/Periscope/PeriscopeUI/README.md) | 1 | 2 | 0 | Unchanged |
| [SnapshotKit](Shared/SnapshotKit/README.md) | 17 | 13 | 0 | Unchanged |
| [SnapshotKitTesting](Shared/SnapshotKitTesting/README.md) | 33 | 35 | 0 | Changed; bounded screening |
| [StuffTestHost](Shared/StuffTestHost/README.md) | 2 | 0 | 0 | Unchanged |
| [TestHostSupport](Shared/TestHostSupport/README.md) | 2 | 0 | 0 | Unchanged |
| [RegionKit](Where/RegionKit/README.md) | 17 | 14 | 0 | Unchanged |
| [RegionViewer](Where/RegionViewer/README.md) | 1 | 0 | 0 | Unchanged |
| [Where](Where/Where/README.md) | 9 | 7 | 0 | Changed; bounded screening |
| [WhereCore](Where/WhereCore/README.md) | 192 | 138 | 0 | Changed; bounded screening |
| [WhereCrashReporting](Where/WhereCrashReporting/README.md) | 3 | 2 | 0 | Unchanged |
| [WhereIntents](Where/WhereIntents/README.md) | 15 | 9 | 0 | Changed; bounded screening |
| [WherePresentation](Where/WherePresentation/README.md) | 8 | 5 | 0 | Changed; bounded screening |
| [WhereShareExtension](Where/WhereShareExtension/README.md) | 6 | 0 | 0 | Changed; bounded screening |
| [WhereUI](Where/WhereUI/README.md) | 466 | 241 | 72 | Changed; bounded screening |
| [WhereWidgetUI](Where/WhereWidgetUI/README.md) | 11 | 3 | 0 | Changed; bounded screening |
| [WhereWidgets](Where/WhereWidgets/README.md) | 10 | 0 | 0 | Changed; bounded screening |

**Totals:** 30 production leaf modules, **1,070 source files, 653 test/support files and 80 leaf image suites**.
The November 30 totals were 28 / 1,062 / 648 / 80. WherePresentation and WhereWidgetUI are the new leaves.
Two unwired JournalBenchmark prototype sources remain excluded. Tools adds one image suite.
There are **975 reference PNGs**, compared with 970 on November 30 and 972 in the December 2 partial pass.
The shard plan validates **81 suites: 32 / 24 / 25 planned, zero intake**. Image presence is not visual verification.

## Cross-cutting themes

- Module extraction moves symbols and localized copy; old filenames and per-module counts can become misleading.
- Native package targets retire earlier layout and linkage constraints, while independent process-isolation questions retain their own conditions.
- Merged device attribution still needs live transport and rollout validation; synthetic tests cannot prove CloudKit delivery.
- Interaction fixes and historical snapshot results do not renew performance measurements or physical touch evidence.
- Planning and CI groundwork remain distinct from shipped product features.

## Checks and limits

Host: macOS. This PR changes only this Markdown report.

- `PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=Tools/Tests python3 -m unittest test_ci_changes test_ci_workflows test_test_selection test_pr_change_counts test_snapshot_shards`: **124 passed**.
- `./snapshot-shards check`: passed, 81 suites.
- Installed pinned Ruby 3.4.10 executing `./sync-agents --check`: passed, 59 instruction files and 13 owned skills. Optional external skills and Claude links were absent and their checks explicitly skipped.
- Tracked inventory, local report links, complete report diff and `git diff --check` checked before publication.

No `./test`, architecture execution, SwiftFormat, simulator, rendered-image review, browser walkthrough, physical-device, VoiceOver, CloudKit or performance run was performed for this documentation-only change.
Historical PR tests are attributed evidence, not fresh executions. There is no Linear access blocker.
The remaining verification limit is selective static screening rather than fresh acceptance testing of the entire backlog.
