# Swift Module Audit Report

**Date:** December 14, 2026 (America/Los_Angeles)
**Reviewed source:** `0bf7d8a5aa0b8fedd36e5fe2963f9415eef688a6`, fetched from `origin/main`.
**Prior completed audit:** December 7, 2026, source `5529aea29`, in the still-open [PR #634](https://github.com/kyleve/Stuff/pull/634).
**Continuation:** This isolated worktree continues that PR and merges current main. December 7 superseded the December 2 access-blocked partial pass; the last audit on main remains November 30.

[Linear’s Stuff team](https://linear.app/kve/team/STU/all) owns actionable work under [BACKLOG.md](BACKLOG.md).
This report records bounded verification and inventory, not a second backlog.

## Access and coverage

The pinned CLI verified STU access through macOS Keychain using an authorized host invocation after sandbox credential and network failures.
The explicit all-assignee/all-state list and paginated API including archives returned the same **369 unique issues**, with complete comment connections.
There were **no Triage submissions**. Initial states: 155 Backlog, 30 In Review, 6 Todo, 1 In Progress and 177 Done.
After the closure below: **191 open issues**, 178 Done and 29 In Review; other states unchanged.

All 192 initially open records were screened by area and title against the change window; 64 descriptions cite changed filenames (including broad README matches).
Detailed source checks concentrated on region artwork, planned-stay conflict protection, localization counts and Flyover's changed CSS.
Unchanged module comparisons retain earlier evidence. This is selective static re-verification, not fresh acceptance testing of every issue or exhaustive historical code review.
Completed and archived descriptions were retrieved for duplicate screening. No supported new finding required filing.

## Linear reconciliation

Each current issue and comments were read immediately before its write; saved results were inspected. Prior descriptions and human priorities and labels were preserved.

- **Closed [STU-367](https://linear.app/kve/issue/STU-367):** #664 merged December 8. Requested-file loading, full-geometry recovery and all-path/projection coverage match the precomputed-artwork implementation. The merged PR records geometry equivalence, simulator, snapshot and generator checks. Device and distribution acceptance remain with STU-363; no new performance or visual verification is claimed.
- **Updated [STU-363](https://linear.app/kve/issue/STU-363):** #655/#657/#664 merged December 8. European tracking is implemented; release acceptance remains open for devices, installed integrations, sync, signed packaging and distribution.
- **Updated [STU-366](https://linear.app/kve/issue/STU-366):** #657 has merged, superseding the wait-for-merge note. Physical scrolling and spoken VoiceOver remain unverified, so the issue stays open.
- **Updated [STU-359](https://linear.app/kve/issue/STU-359):** #717 merged December 12. The editor carries its original value and the coordinator rejects stale changes with `stayChanged`. The old existence-only description is superseded; retries, generation changes and original-edit-time offline ordering still need acceptance evidence.
- **Updated [STU-243](https://linear.app/kve/issue/STU-243):** WhereUI has 1,071 catalog keys, 863 without nonempty comments, compared with 1,048/840 on December 7. These are module-local counts, not translation-completeness measures.

**This run: 0 created, 4 open issues materially updated, 1 closed.** December 7's separate totals were 0/4/1, including STU-148's closure; those actions were not repeated.

## Area findings and verified-clean scope

Initial open counts by area label; multi-area issues may be counted more than once.

| Area | Bounded result |
| --- | --- |
| Repository (36) | Installer registration, signing and artwork changes were screened against the open work. Mr Review's #714 remains open; registration is not delivery. STU-345's affected-selection requirement remains open. Focused host checks cover changed installer helpers. |
| Where (102) | Region and stale-editor evidence reconciled above. Onboarding location explanations and linked travel-day editing landed; they do not establish two-phone onboarding preservation in open #720. Device, sync and release requirements remain open. |
| Broadway (8) | Guidance consolidation changed documentation; source/test content unchanged. Existing cache, observer and catalog requirements retain their prior evidence. |
| CreditKit (1) | Source/test content unchanged; STU-9 retains prior evidence. |
| Flyover (5) | #701 removes repeated atlas blur and opacity/transform transitions while retaining inspector blur. Its new browser regression checks live effects and image residency. No browser run or closure of existing interaction requirements in this audit. |
| Inspector (4) | Source/test content unchanged; error handling and image requirements remain open. |
| JournalKit (2) | Source/test content unchanged; durability and concurrent-append requirements remain open. |
| LifecycleKit (1) | Source/test content unchanged; duplicate-ID trap coverage remains open. |
| Periscope (19) | Source/test content unchanged; open-span and fetch semantics retain prior evidence. |
| SnapshotKit / SnapshotKitTesting (14) | Source/test content unchanged; runtime/image acceptance remains open. Shard assignments changed and validate below. |

“Verified clean” is limited to executed checks, inventory, report links and unchanged-source comparisons. It does not mean an area has no defects.
Current RegionKit and WhereUI READMEs describe the new resource and editing behavior; no additional module-documentation correction was established.

## Changes since the previous audit

The range `5529aea29..0bf7d8a5a` contains **14 first-parent merged PRs and 814 changed files**, including moved geometry and image references.
The screen used merge metadata, issue evidence and selective source inspection. Product runtime acceptance was not renewed.

| PR | Change screened | Merge date (UTC) |
| --- | --- | --- |
| [#655](https://github.com/kyleve/Stuff/pull/655) | feat(where): track 12 European countries offline | 2026-12-08 |
| [#657](https://github.com/kyleve/Stuff/pull/657) | feat(where): show region silhouettes in pickers | 2026-12-08 |
| [#695](https://github.com/kyleve/Stuff/pull/695) | Register Mr Review on the shared iOS install site | 2026-12-08 |
| [#680](https://github.com/kyleve/Stuff/pull/680) | docs(broadway): consolidate duplicated agent guidance | 2026-12-08 |
| [#682](https://github.com/kyleve/Stuff/pull/682) | ci(snapshots): rebalance three suites from recent timings | 2026-12-08 |
| [#681](https://github.com/kyleve/Stuff/pull/681) | docs(review): probe deployed installer controller compatibility | 2026-12-08 |
| [#664](https://github.com/kyleve/Stuff/pull/664) | perf(where): bundle precomputed region artwork in RegionKit | 2026-12-08 |
| [#673](https://github.com/kyleve/Stuff/pull/673) | Keep planning decisions and replacement work in the right PR | 2026-12-08 |
| [#700](https://github.com/kyleve/Stuff/pull/700) | feat(where): explain location access before restoring a backup | 2026-12-09 |
| [#701](https://github.com/kyleve/Stuff/pull/701) | fix(flyover): reduce Safari GPU memory when viewing the atlas on iPhone | 2026-12-09 |
| [#716](https://github.com/kyleve/Stuff/pull/716) | fix(agents): install external skills in Claude sessions; keep update-main explicit | 2026-12-11 |
| [#717](https://github.com/kyleve/Stuff/pull/717) | feat(where): link travel days and simplify planned stay editing | 2026-12-12 |
| [#722](https://github.com/kyleve/Stuff/pull/722) | fix(installer): sign Where Dev for Development iCloud | 2026-12-13 |
| [#725](https://github.com/kyleve/Stuff/pull/725) | feat(InstallerKit): show Mr Review’s light and dark app icons | 2026-12-13 |

## Module inventory

Counts cover tracked Swift files in documented production leaf Sources, Tests and SnapshotTests directories.
Test/support includes image-suite files; these are file counts, not executed tests. Each leaf has README and AGENTS documents.
Comparison is against December 7. Changed means source/test/resource content changed, not full acceptance re-verification.

| Module | Source | Test/support | Image suite | Source/test/resource comparison |
| --- | ---: | ---: | ---: | --- |
| [BroadwayCatalog](Shared/Broadway/BroadwayCatalog/README.md) | 1 | 1 | 0 | Unchanged |
| [BroadwayCore](Shared/Broadway/BroadwayCore/README.md) | 23 | 15 | 0 | Unchanged |
| [BroadwayUI](Shared/Broadway/BroadwayUI/README.md) | 9 | 5 | 0 | Unchanged |
| [CreditKit](Shared/CreditKit/README.md) | 2 | 3 | 0 | Unchanged |
| [Flyover](Shared/Flyover/README.md) | 61 | 22 | 1 | Unchanged |
| [Inspector](Shared/Inspector/README.md) | 31 | 16 | 1 | Unchanged |
| [InstallerKit](Shared/InstallerKit/README.md) | 10 | 11 | 0 | Unchanged |
| [InstallerKitUI](Shared/InstallerKitUI/README.md) | 32 | 13 | 5 | Unchanged |
| [JournalKit](Shared/JournalKit/README.md) | 2 | 3 | 0 | Unchanged |
| [LifecycleKit](Shared/LifecycleKit/README.md) | 8 | 10 | 0 | Unchanged |
| [LifecycleKitUI](Shared/LifecycleKitUI/README.md) | 6 | 4 | 0 | Unchanged |
| [PeriscopeCore](Shared/Periscope/PeriscopeCore/README.md) | 53 | 49 | 0 | Unchanged |
| [PeriscopeMacros](Shared/Periscope/PeriscopeMacros/README.md) | 6 | 4 | 0 | Unchanged |
| [PeriscopeTools](Shared/Periscope/PeriscopeTools/README.md) | 33 | 28 | 1 | Unchanged |
| [PeriscopeUI](Shared/Periscope/PeriscopeUI/README.md) | 1 | 2 | 0 | Unchanged |
| [SnapshotKit](Shared/SnapshotKit/README.md) | 17 | 13 | 0 | Unchanged |
| [SnapshotKitTesting](Shared/SnapshotKitTesting/README.md) | 33 | 35 | 0 | Unchanged |
| [StuffTestHost](Shared/StuffTestHost/README.md) | 2 | 0 | 0 | Unchanged |
| [TestHostSupport](Shared/TestHostSupport/README.md) | 2 | 0 | 0 | Unchanged |
| [RegionKit](Where/RegionKit/README.md) | 22 | 15 | 0 | Changed; bounded screening |
| [RegionViewer](Where/RegionViewer/README.md) | 1 | 0 | 0 | Unchanged |
| [Where](Where/Where/README.md) | 9 | 7 | 0 | Changed; bounded screening |
| [WhereCore](Where/WhereCore/README.md) | 193 | 139 | 0 | Changed; bounded screening |
| [WhereCrashReporting](Where/WhereCrashReporting/README.md) | 3 | 2 | 0 | Unchanged |
| [WhereIntents](Where/WhereIntents/README.md) | 15 | 9 | 0 | Changed; bounded screening |
| [WherePresentation](Where/WherePresentation/README.md) | 8 | 5 | 0 | Changed; bounded screening |
| [WhereShareExtension](Where/WhereShareExtension/README.md) | 6 | 0 | 0 | Unchanged |
| [WhereUI](Where/WhereUI/README.md) | 470 | 242 | 72 | Changed; bounded screening |
| [WhereWidgetUI](Where/WhereWidgetUI/README.md) | 11 | 3 | 0 | Changed; bounded screening |
| [WhereWidgets](Where/WhereWidgets/README.md) | 10 | 0 | 0 | Unchanged |

**Totals:** 30 production leaf modules, **1,080 source files, 656 test/support files and 80 leaf image suites**.
December 7 totals were 30 / 1,070 / 653 / 80. Two unwired JournalBenchmark prototype sources remain excluded. Tools adds one image suite.
There are **993 reference PNGs**, compared with 975 on December 7.
The shard plan validates **81 suites: 35 / 23 / 23 planned, zero intake**. Image presence is not visual verification.

## Cross-cutting themes

- Merged implementation and release acceptance are separate: country tracking and silhouettes retain explicit device and distribution requirements.
- Source changes can invalidate old defect explanations without satisfying every original acceptance condition, as with stale planned-stay saves.
- Precomputed artwork moves first-use geometry work into generated resources; historical Mac measurements do not establish device performance.
- Planning, installer registration and CI groundwork do not establish delivery of open product PRs.

## Checks and limits

Host: macOS. This PR changes only this Markdown report.

- `PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=Tools/Tests python3 -m unittest test_ci_changes test_ci_workflows test_test_selection test_pr_change_counts test_snapshot_shards test_circleci_archive test_signing_profiles test_installer_apps test_installer_distribution`: **173 passed**.
- `./snapshot-shards check`: passed, 81 suites.
- Installed pinned Ruby 3.4.10 running `./sync-agents --check`: passed, 59 instruction files and 13 owned skills. Optional external skills and Claude links absent; related checks explicitly skipped.
- Tracked inventory, local report links, complete report diff and `git diff --check` checked before publication.

No `./test`, architecture execution, SwiftFormat, simulator, rendered-image review, browser walkthrough, physical-device, VoiceOver, CloudKit or performance run was performed for this documentation-only change.
Historical PR tests are attributed evidence, not fresh executions. There is no remaining Linear access blocker.
The verification limit is selective static screening rather than fresh acceptance testing of the entire backlog.
