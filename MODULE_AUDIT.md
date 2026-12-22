# Swift Module Audit Report

**Date:** December 21, 2026 (America/New_York)
**Reviewed source:** `b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6`, fetched from `origin/main`.
**Prior completed audit:** December 14, 2026, source `0bf7d8a5aa0b8fedd36e5fe2963f9415eef688a6`, published in [PR #634](https://github.com/kyleve/Stuff/pull/634), merged December 17.
**Worktree:** New isolated branch from current main; no unfinished matching audit PR was found.

[Linear’s Stuff team](https://linear.app/kve/team/STU/all) owns actionable work under [BACKLOG.md](BACKLOG.md).
This report records bounded verification and inventory, not a second backlog.

## Access and coverage

The pinned CLI verified STU through an authorized host invocation using macOS Keychain after sandbox network failures.
The explicit all-assignee/all-state list and paginated API including archives returned identical sets of **403 unique issues**; all comments connections were complete.
There were **no Triage submissions**. Initial states: 160 Backlog, 52 In Review, 6 Todo, 1 In Progress and 184 Done.
After four closures: **215 open issues**, 188 Done and 48 In Review; other states unchanged.

All 219 initially open titles were screened by area against the change window; 127 descriptions cite changed filenames (including broad README matches).
Detailed checks concentrated on JournalKit test acceptance, PR count classification, CI selection, Settings sync status and catalog counts.
Completed and archived descriptions were retrieved for duplicate screening. No supported new finding required filing.
This is selective static re-verification, not fresh acceptance testing of every issue or exhaustive historical code review.

## Linear reconciliation

Current descriptions and comments were read immediately before each write; saved results, priorities, labels and intended states were checked afterward. Original descriptions and human decisions were preserved.

- **Closed [STU-25](https://linear.app/kve/issue/STU-25):** #732 merged December 16. Concurrent journal append tests now propagate the original error through a throwing task group while retaining count, uniqueness and ordering assertions.
- **Closed [STU-26](https://linear.app/kve/issue/STU-26):** #732 supplies a dedicated failing full-sync regression, distinguishes process-death writes, and verifies recovery and a later successful flush. Historical selected iOS test evidence supports these two closures; no physical power-loss claim is made.
- **Closed [STU-381](https://linear.app/kve/issue/STU-381):** #740 merged December 18. TLA+ modules and checker inputs are classified together with category boundaries and totals covered by public-command tests.
- **Closed [STU-390](https://linear.app/kve/issue/STU-390):** #752 merged December 19. Framework subtotals preserve file totals, renames, deletions and binary counts. Fresh command tests supplement historical #739 comparison and GitHub rendering evidence.
- **Updated [STU-243](https://linear.app/kve/issue/STU-243):** WhereUI has 1,134 catalog keys, 923 without nonempty comments (December 14: 1,071/863). These are module-local counts, not translation completeness.
- **Updated [STU-362](https://linear.app/kve/issue/STU-362):** #723 merged December 14; Settings exposes sync status after Privacy & Diagnostics. Signed-phone CloudKit direction/time and spoken VoiceOver acceptance remain open.
- **Updated [STU-400](https://linear.app/kve/issue/STU-400):** #766 and #789 merged December 20. CI recognizes editor-only changes; hosted selection and merge reuse were not verified in this audit and remain open.
- **Updated [STU-404](https://linear.app/kve/issue/STU-404):** #785/#786 merged December 20. Streets navigation is present; deployment and physical-device requirements remain unverified.

**This run: 0 created, 4 open issues materially updated, 4 closed.** December 14's separate totals were 0/4/1; those actions were not repeated.

## Area findings and verified-clean scope

Counts are initial open issue counts by area label; multi-area issues may appear more than once.

| Area | Bounded result |
| --- | --- |
| Repository (48) | PR count requests closed against merged source and fresh command tests. Station Type dominated the change window; merged artwork work does not alone establish visual or deployed correctness. CI selection acceptance remains open. |
| Where (116) | Sync status and catalog evidence reconciled. Onboarding preservation, calendar tooltips, welcome cards, Elsewhere and flight animation changes were screened through change metadata; physical sync, accessibility and interaction acceptance were not renewed. |
| Broadway (9) | Tooltip and main-actor stylesheet changes landed. #732 explicitly retains cache lifetime and observer work in STU-6/STU-5; no closure inferred from refactoring. |
| CreditKit (1) | Binary attribution handling changed; existing slug-validation request remains open. |
| Flyover (6) | Stylesheet isolation and local browser worker count changed; no browser execution or interaction closure. |
| Inspector (4) | Source/test/resource content unchanged; previous error and image requirements remain open. |
| JournalKit (2) | Both test gaps closed against current source and historical #732 test execution. No fresh simulator run. |
| LifecycleKit (1) | Launch promotion and reset ownership changed; duplicate-ID trap request remains open. |
| Periscope (20) | Span and journal-consumer changes screened; no fresh runtime acceptance or closure. |
| SnapshotKit / SnapshotKitTesting (14) | Source/test/resource content unchanged; runtime/image acceptance remains open. Shard plan validated below. |

“Verified clean” is limited to executed checks, inventory, links and unchanged-source comparisons. It does not mean an area has no defects.
No additional module-documentation correction was established in the bounded source checks.

## Changes since the previous audit

The range `0bf7d8a5..b8ce6a3af` contains **53 first-parent merged PRs and 892 changed files**.
The screen used merge metadata, issue evidence and selective source inspection. Product runtime acceptance was not renewed.

| PR | Change screened | Commit date |
| --- | --- | --- |
| [#788](https://github.com/kyleve/Stuff/pull/788) | test(subway-tile): separate rendering snapshots from fast editor tests | 2026-12-20 |
| [#787](https://github.com/kyleve/Stuff/pull/787) | feat(subway-tile): open signs and mosaics in 3D by default | 2026-12-20 |
| [#789](https://github.com/kyleve/Stuff/pull/789) | fix(ci): avoid redundant native builds after Subway Mosaic merges | 2026-12-20 |
| [#786](https://github.com/kyleve/Stuff/pull/786) | feat(subway-tile): render five eras of San Francisco street signs | 2026-12-20 |
| [#785](https://github.com/kyleve/Stuff/pull/785) | feat(subway-tile): add Transit and Streets to the editor | 2026-12-20 |
| [#784](https://github.com/kyleve/Stuff/pull/784) | perf(subway-tile): reuse WebGL programs and speed up preview tests | 2026-12-20 |
| [#783](https://github.com/kyleve/Stuff/pull/783) | feat(subway-tile): light and weather the seven Before Helvetica signs | 2026-12-20 |
| [#782](https://github.com/kyleve/Stuff/pull/782) | feat(subway-tile): fill the browser tab with a floating editor | 2026-12-20 |
| [#781](https://github.com/kyleve/Stuff/pull/781) | feat(subway-tile): group preview tools and make Reset reversible | 2026-12-20 |
| [#780](https://github.com/kyleve/Stuff/pull/780) | feat(subway-tile): bring back historic station names and pre-Helvetica signs | 2026-12-20 |
| [#779](https://github.com/kyleve/Stuff/pull/779) | feat(subway-tile): map the NYC archive and compare station photos | 2026-12-20 |
| [#778](https://github.com/kyleve/Stuff/pull/778) | feat(subway-tile): finish the station walls and add a second Columbus Circle tablet | 2026-12-20 |
| [#777](https://github.com/kyleve/Stuff/pull/777) | feat(subway-tile): follow the original 28 IRT stops in route order | 2026-12-20 |
| [#776](https://github.com/kyleve/Stuff/pull/776) | feat(subway-tile): pair editable mosaics with station walls | 2026-12-20 |
| [#774](https://github.com/kyleve/Stuff/pull/774) | feat(subway-tile): model Broadway’s 72 St panel and historic IRT ceramics | 2026-12-20 |
| [#773](https://github.com/kyleve/Stuff/pull/773) | feat(subway-tile): browse station collections and try personal lettering | 2026-12-20 |
| [#772](https://github.com/kyleve/Stuff/pull/772) | feat(subway-tile): add 88 photo-referenced station and vehicle designs | 2026-12-20 |
| [#770](https://github.com/kyleve/Stuff/pull/770) | docs(mosaic): organize the README screenshots and store them in Git LFS | 2026-12-20 |
| [#771](https://github.com/kyleve/Stuff/pull/771) | refactor(mosaic): group the editor, artwork and rendering code by folder | 2026-12-20 |
| [#769](https://github.com/kyleve/Stuff/pull/769) | perf(mosaic): skip stale renders, reuse PNG previews and recover workers | 2026-12-20 |
| [#768](https://github.com/kyleve/Stuff/pull/768) | fix(mosaic): fit Muni light rail displays to each car | 2026-12-20 |
| [#767](https://github.com/kyleve/Stuff/pull/767) | feat(mosaic): restore color and depth to 3D subway tiles | 2026-12-20 |
| [#766](https://github.com/kyleve/Stuff/pull/766) | perf(ci): run focused web checks for Subway Mosaic changes | 2026-12-20 |
| [#765](https://github.com/kyleve/Stuff/pull/765) | feat(mosaic): switch every editor between 2D and 3D | 2026-12-20 |
| [#764](https://github.com/kyleve/Stuff/pull/764) | feat(mosaic): add a BART Arrivals tab and in-place 3D controls | 2026-12-20 |
| [#763](https://github.com/kyleve/Stuff/pull/763) | feat(mosaic): detail transit displays and print flat NYC signs | 2026-12-19 |
| [#761](https://github.com/kyleve/Stuff/pull/761) | feat(mosaic): add an optional 3D scene for BART lightboxes | 2026-12-19 |
| [#760](https://github.com/kyleve/Stuff/pull/760) | feat(mosaic): light Muni, BART and MTA signs with realistic materials | 2026-12-19 |
| [#758](https://github.com/kyleve/Stuff/pull/758) | feat(mosaic): design Muni and BART signs alongside the MTA | 2026-12-19 |
| [#757](https://github.com/kyleve/Stuff/pull/757) | feat(mosaic): design modern subway, LIRR and Metro-North signs | 2026-12-20 |
| [#756](https://github.com/kyleve/Stuff/pull/756) | feat(mosaic): customize complete station walls from editable examples | 2026-12-20 |
| [#755](https://github.com/kyleve/Stuff/pull/755) | feat(mosaic): publish Station Type and move the app library to apps/ | 2026-12-20 |
| [#752](https://github.com/kyleve/Stuff/pull/752) | feat(tooling): break down PR app and test counts by framework | 2026-12-19 |
| [#740](https://github.com/kyleve/Stuff/pull/740) | feat(tooling): count TLA+ models and checker inputs separately in PRs | 2026-12-18 |
| [#637](https://github.com/kyleve/Stuff/pull/637) | docs(where): record iCloud Sync Status and plan CloudKit logging | 2026-12-18 |
| [#735](https://github.com/kyleve/Stuff/pull/735) | feat(WhereUI): animate flight banners and show route endpoints | 2026-12-18 |
| [#737](https://github.com/kyleve/Stuff/pull/737) | feat(where): stamp region welcome cards on arrival | 2026-12-18 |
| [#736](https://github.com/kyleve/Stuff/pull/736) | feat(where): reveal Elsewhere from Locations | 2026-12-18 |
| [#634](https://github.com/kyleve/Stuff/pull/634) | docs: reconcile December 14 Linear backlog audit | 2026-12-17 |
| [#731](https://github.com/kyleve/Stuff/pull/731) | Simplify review guidance and catch silent enum fallbacks in Bumper Bowling | 2026-12-17 |
| [#733](https://github.com/kyleve/Stuff/pull/733) | build(tools): share app setup and add plan and protocol review tools | 2026-12-17 |
| [#732](https://github.com/kyleve/Stuff/pull/732) | Make journal rotation, launch promotion and stylesheet caching explicit | 2026-12-16 |
| [#656](https://github.com/kyleve/Stuff/pull/656) | feat(where): inspect individual calendar days with interactive tooltips | 2026-12-15 |
| [#723](https://github.com/kyleve/Stuff/pull/723) | feat(where): show iCloud Sync Status in Settings | 2026-12-14 |
| [#730](https://github.com/kyleve/Stuff/pull/730) | docs: review who owns state and when a write is safe | 2026-12-14 |
| [#720](https://github.com/kyleve/Stuff/pull/720) | feat(where): sync Where Dev downloads and preserve regions during setup | 2026-12-14 |
| [#627](https://github.com/kyleve/Stuff/pull/627) | docs(where): plan safe onboarding and shared-history edits | 2026-12-14 |
| [#718](https://github.com/kyleve/Stuff/pull/718) | docs(where): plan the two-phone iCloud rollout | 2026-12-14 |
| [#724](https://github.com/kyleve/Stuff/pull/724) | fix(Where): refresh blocked widgets when the app reopens | 2026-12-14 |
| [#729](https://github.com/kyleve/Stuff/pull/729) | perf(test): speed up Periscope macro tests on macOS | 2026-12-14 |
| [#726](https://github.com/kyleve/Stuff/pull/726) | ci(snapshots): rebalance planned stays from recent timings | 2026-12-14 |
| [#728](https://github.com/kyleve/Stuff/pull/728) | perf(Flyover): use six Playwright workers locally | 2026-12-14 |
| [#727](https://github.com/kyleve/Stuff/pull/727) | docs(review): probe signed iCloud export environments | 2026-12-14 |

## Module inventory

Counts cover tracked Swift files in documented production leaf Sources, Tests and SnapshotTests directories.
Test/support includes image-suite files; these are file counts, not executed tests. Comparison is against December 14.
Changed means source/test/resource content changed, not full acceptance re-verification.

| Module | Source | Test/support | Image suite | Source/test/resource comparison |
| --- | ---: | ---: | ---: | --- |
| [BroadwayCatalog](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Broadway/BroadwayCatalog/README.md) | 1 | 1 | 0 | Unchanged |
| [BroadwayCore](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Broadway/BroadwayCore/README.md) | 22 | 14 | 0 | Changed; bounded screening |
| [BroadwayUI](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Broadway/BroadwayUI/README.md) | 13 | 6 | 0 | Changed; bounded screening |
| [CreditKit](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/CreditKit/README.md) | 2 | 3 | 0 | Unchanged |
| [Flyover](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Flyover/README.md) | 61 | 22 | 1 | Changed; bounded screening |
| [Inspector](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Inspector/README.md) | 31 | 16 | 1 | Unchanged |
| [InstallerKit](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/InstallerKit/README.md) | 10 | 11 | 0 | Changed; bounded screening |
| [InstallerKitUI](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/InstallerKitUI/README.md) | 32 | 13 | 5 | Changed; bounded screening |
| [JournalKit](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/JournalKit/README.md) | 2 | 3 | 0 | Changed; bounded screening |
| [LifecycleKit](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/LifecycleKit/README.md) | 8 | 10 | 0 | Changed; bounded screening |
| [LifecycleKitUI](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/LifecycleKitUI/README.md) | 6 | 4 | 0 | Unchanged |
| [PeriscopeCore](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Periscope/PeriscopeCore/README.md) | 53 | 49 | 0 | Changed; bounded screening |
| [PeriscopeMacros](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Periscope/PeriscopeMacros/README.md) | 6 | 4 | 0 | Unchanged |
| [PeriscopeTools](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Periscope/PeriscopeTools/README.md) | 33 | 28 | 1 | Changed; bounded screening |
| [PeriscopeUI](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/Periscope/PeriscopeUI/README.md) | 1 | 2 | 0 | Unchanged |
| [SnapshotKit](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/SnapshotKit/README.md) | 17 | 13 | 0 | Unchanged |
| [SnapshotKitTesting](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/SnapshotKitTesting/README.md) | 33 | 35 | 0 | Unchanged |
| [StuffTestHost](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/StuffTestHost/README.md) | 2 | 0 | 0 | Unchanged |
| [TestHostSupport](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Shared/TestHostSupport/README.md) | 2 | 0 | 0 | Unchanged |
| [RegionKit](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/RegionKit/README.md) | 22 | 15 | 0 | Unchanged |
| [RegionViewer](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/RegionViewer/README.md) | 1 | 0 | 0 | Unchanged |
| [Where](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/Where/README.md) | 9 | 7 | 0 | Changed; bounded screening |
| [WhereCore](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/WhereCore/README.md) | 194 | 140 | 0 | Changed; bounded screening |
| [WhereCrashReporting](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/WhereCrashReporting/README.md) | 3 | 2 | 0 | Unchanged |
| [WhereIntents](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/WhereIntents/README.md) | 15 | 9 | 0 | Unchanged |
| [WherePresentation](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/WherePresentation/README.md) | 8 | 5 | 0 | Unchanged |
| [WhereShareExtension](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/WhereShareExtension/README.md) | 6 | 0 | 0 | Unchanged |
| [WhereUI](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/WhereUI/README.md) | 501 | 250 | 76 | Changed; bounded screening |
| [WhereWidgetUI](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/WhereWidgetUI/README.md) | 11 | 3 | 0 | Changed; bounded screening |
| [WhereWidgets](https://github.com/kyleve/Stuff/blob/b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6/Where/WhereWidgets/README.md) | 10 | 0 | 0 | Changed; bounded screening |

**Totals:** 30 production leaf modules, **1,115 source files, 665 test/support files and 84 leaf image-suite files**.
December 14 totals were 30 / 1,080 / 656 / 80. Two unwired JournalBenchmark prototype sources remain excluded. Tools adds one image suite.
There are **1,059 reference PNGs**, compared with 993 on December 14. Image presence is not visual verification.
The shard plan validates **85 suites: 36 / 22 / 23 planned, four intake**.

## Cross-cutting themes

- Merged implementation and release acceptance remain separate, particularly for CloudKit, VoiceOver and Station Type deployment.
- Source refactoring can supersede old explanations without satisfying cache lifetime, observer or device requirements.
- Public-command regression tests provide direct evidence for reporting-tool acceptance; historical simulator evidence is attributed separately.
- Open motion, sync and Mr Review PRs remain open work; planning and registration do not establish delivery.

## Checks and limits

Host: macOS. This PR changes only this Markdown report.

- `PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=Tools/Tests python3 -m unittest test_pr_change_counts test_ci_changes test_ci_workflows test_snapshot_shards test_test_selection`: **138 passed**.
- `./snapshot-shards check`: passed, 85 suites including four intake.
- Pinned Ruby 3.4.10 `./sync-agents --check`: passed, 60 instruction files and 13 owned skills; absent optional external skills and Claude links were explicitly skipped. Command-local mise state resolved the sandbox write restriction.
- Report inventory, local links, complete diff against current main and `git diff --check` checked before publication.

No `./test`, architecture execution, SwiftFormat, simulator, rendered-image review, browser walkthrough, physical-device, VoiceOver, CloudKit or performance run was performed for this documentation-only change.
Historical PR tests are attributed evidence, not fresh executions. There is no remaining Linear access blocker.
The verification limit is selective static screening rather than fresh acceptance testing of the entire backlog.
