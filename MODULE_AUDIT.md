# Swift Module Audit Report

**Date:** December 28, 2026 (America/New_York)
**Reviewed source:** `459335479a9deb7fb17a99e0442c855dc352bbeb`, fetched from `origin/main`.
**Prior completed audit:** December 21, 2026, source `b8ce6a3af8ff75dd676b5c6df5f1beb5fd1417a6`, published in [PR #797](https://github.com/kyleve/Stuff/pull/797), merged December 21.
**Worktree:** New isolated branch from current main; no unfinished matching audit PR was found.

[Linear’s Stuff team](https://linear.app/kve/team/STU/all) owns actionable work under [BACKLOG.md](BACKLOG.md).
This report records bounded verification and inventory, not a second backlog.

## Access and coverage

The pinned CLI verified STU through an authorized host invocation using macOS Keychain after sandbox credential/network failures.
The explicit all-assignee/all-state list and paginated API including archives returned identical sets of **413 unique issues**; all comments connections were complete. No archived issues were returned.
There were **no Triage submissions**. Initial states: 159 Backlog, 53 In Review, 11 Todo, 1 In Progress and 189 Done.
A fresh complete list after two closures confirmed **222 open issues**: 158 Backlog, 52 In Review, 11 Todo and 1 In Progress; **191 Done**.

All 224 initially open titles were screened by area against the change window; 175 descriptions cite filenames with content changes (including broad README matches, excluding exact renames).
Detailed checks concentrated on the full-validation CI policy, structural-review guidance, Broadway’s formerly empty test suite, Where calendar/timeline changes, Elsewhere layout and catalog counts.
Completed and archived history was retrieved for duplicate screening. No supported new finding required filing.
This is selective static re-verification, not fresh acceptance testing of every issue or exhaustive historical code review.

## Linear reconciliation

Current descriptions and comments were read immediately before each write. Saved descriptions, priorities, labels and intended states were inspected afterward. Original descriptions and human decisions were preserved.

- **Closed [STU-3](https://linear.app/kve/issue/STU-3):** #799 merged December 21. BroadwayCatalog now has a launch/packaging smoke test checking the app host’s bundle ID and iPhone/iPad families. The current test and historical iOS 27.2 execution establish the formerly empty-suite request. Shared-host migration, environment seeding and the gallery remain separate open issues.
- **Closed [STU-408](https://linear.app/kve/issue/STU-408):** #815 merged December 23 and #834 refined it December 26. Structural discovery, prework, reassessment, test boundaries and independent reviewer selection are in the guidance. Fresh guidance checks passed; representative task-route exercises and skill validation are attributed to #815.
- **Updated [STU-147](https://linear.app/kve/issue/STU-147):** #819 removes the affected-bundle parser. The original Tuist evaluation was not performed; its premise is now historical and the issue remains open.
- **Updated [STU-243](https://linear.app/kve/issue/STU-243):** WhereUI’s relocated catalog has 1,135 keys, 923 without nonempty comments (December 21: 1,134/923). These are module-local counts, not translation completeness.
- **Updated [STU-400](https://linear.app/kve/issue/STU-400):** #819 intentionally removes Station Type-only selection and merge reuse. The earlier optimization is superseded policy, not completed acceptance.
- **Updated [STU-406](https://linear.app/kve/issue/STU-406):** #801/#804 landed, but #819 subsequently removed their selection rollout and nightly backstop. Historical rollout measurements cannot verify current behavior.
- **Updated [STU-407](https://linear.app/kve/issue/STU-407):** #819 is merged; #814 and #820 remain open. Package/fixture handoff, future selection and fallback reporting remain open under the owner’s full-validation decision.
- **Updated [STU-409](https://linear.app/kve/issue/STU-409):** the failing cross-provider web-verifier path was removed. No fresh three-PR-stack acceptance was executed, so the original stack guarantee remains unverified and the issue stays open.

**This run: 0 created, 6 open issues materially updated, 2 closed.** December 21’s separate totals were 0/4/4; those actions were not repeated.

## Area findings and verified-clean scope

Counts are initial open issue counts by area label; multi-area issues may appear more than once.

| Area | Bounded result |
| --- | --- |
| Repository (49) | Reconciled CI policy and guidance delivery. Current workflows run full validation on ordinary bottom PRs and main; upper PRs keep lint/guidance. Source and command tests do not renew hosted-stack or release acceptance. |
| Where (119) | Catalog evidence refreshed. #833’s cross-year plans/gaps and #800’s Elsewhere inset were inspected selectively. Timeline loading/error and eager Elsewhere descriptor concerns remain open. Physical-device, spoken VoiceOver, CloudKit and interaction acceptance were not renewed. |
| Broadway (9) | Closed the empty Catalog suite request using source and historical execution. Core/UI source and test contents are unchanged after accounting for relocation. The app-host exception, missing environment seeding and placeholder gallery remain open. |
| CreditKit (1) | Production source/test/resource contents unchanged after relocation; slug-validation request remains open. |
| Flyover (6) | Native source/test/resource contents unchanged after relocation. Web/tool ownership moved; no fresh browser or interaction closure. |
| Inspector (4) | Source/test/resource contents unchanged after relocation; existing error and image requirements remain open. |
| JournalKit (0) | Source/test/resource contents unchanged after relocation. December 21 closures retained; no fresh simulator execution. |
| LifecycleKit (1) | Source/test/resource contents unchanged after relocation; duplicate-ID trap request remains open. |
| Periscope (20) | Source/test/resource contents unchanged after relocation; no fresh runtime acceptance or closure. |
| SnapshotKit / SnapshotKitTesting (14) | Production sources unchanged. Reference-path test follows the moved source tree; runtime/image acceptance remains open. Shard plan validated below. |
| Daylight (3) | #831 remains an open planning PR. Private capture and explicit sharing remain selected scope; webcam publishing and a second provider stay exploratory. No implementation, device or account validation inferred. |

“Verified clean” is limited to executed checks, inventory, links and unchanged-content comparisons. It does not mean an area has no defects.
No additional module-documentation correction was established by this report-only change.

## Changes since the previous audit

The range `b8ce6a3af..459335479` contains **33 first-parent merged PRs and 4,373 changed-file records**, including **3,668 exact renames** into the new layout.
The screen used merge metadata, issue evidence and selective source inspection. Product runtime acceptance was not renewed.
The policy changed during this window: earlier selection work is historical after #819. Open #814/#820 outcomes are not treated as shipped.

| PR | Change screened | Commit date |
| --- | --- | --- |
| [#819](https://github.com/kyleve/Stuff/pull/819) | ci: replace test selection with full validation on bottom PRs and main | 2026-12-27 |
| [#833](https://github.com/kyleve/Stuff/pull/833) | feat(where): show next year’s plans and timeline gaps in Your Year | 2026-12-26 |
| [#834](https://github.com/kyleve/Stuff/pull/834) | docs(agents): distinguish essential and accidental complexity | 2026-12-26 |
| [#832](https://github.com/kyleve/Stuff/pull/832) | docs(plans): surface question summaries in plan registers | 2026-12-26 |
| [#829](https://github.com/kyleve/Stuff/pull/829) | feat(tooling): show net lines and break down larger PR sections by module or tool | 2026-12-26 |
| [#828](https://github.com/kyleve/Stuff/pull/828) | docs(plans): summarize every checked-in phase and outline | 2026-12-25 |
| [#826](https://github.com/kyleve/Stuff/pull/826) | docs(planning): open each phase with a short list of outcomes | 2026-12-25 |
| [#817](https://github.com/kyleve/Stuff/pull/817) | docs(agents): allow open PR restacks without a second confirmation | 2026-12-22 |
| [#816](https://github.com/kyleve/Stuff/pull/816) | ci: keep basic checks on upper PRs and run tests at the bottom of the stack | 2026-12-23 |
| [#815](https://github.com/kyleve/Stuff/pull/815) | docs(agents): make structural review part of planning and implementation | 2026-12-23 |
| [#813](https://github.com/kyleve/Stuff/pull/813) | fix(tooling): find Mr Review under Apple/Apps for distribution and tests | 2026-12-22 |
| [#812](https://github.com/kyleve/Stuff/pull/812) | ci: plan distribution once and select archives by dependency | 2026-12-22 |
| [#811](https://github.com/kyleve/Stuff/pull/811) | test(tools): keep simulated failures out of passing CI logs and clear SwiftPM warnings | 2026-12-22 |
| [#810](https://github.com/kyleve/Stuff/pull/810) | fix(ci): reconcile absent PR fields between CircleCI setup and workers | 2026-12-22 |
| [#809](https://github.com/kyleve/Stuff/pull/809) | feat(ci): select affected tool groups and run web checks on one CircleCI Mac | 2026-12-22 |
| [#808](https://github.com/kyleve/Stuff/pull/808) | feat(ci): organize test ownership and report verified coverage and costs | 2026-12-22 |
| [#807](https://github.com/kyleve/Stuff/pull/807) | ci: select tests by input ownership and isolate snapshot rebalances | 2026-12-22 |
| [#806](https://github.com/kyleve/Stuff/pull/806) | docs(ci): track weekly CircleCI costs and GitHub Actions runtime | 2026-12-22 |
| [#804](https://github.com/kyleve/Stuff/pull/804) | ci: run affected iOS tests for production changes | 2026-12-22 |
| [#801](https://github.com/kyleve/Stuff/pull/801) | ci: run affected iOS tests for test-only changes | 2026-12-22 |
| [#803](https://github.com/kyleve/Stuff/pull/803) | refactor(subway-tile): remove unused 2D rendering work | 2026-12-22 |
| [#802](https://github.com/kyleve/Stuff/pull/802) | test(subway-tile): speed up snapshots and remove duplicate visual checks | 2026-12-22 |
| [#796](https://github.com/kyleve/Stuff/pull/796) | feat(subway-tile): draw BART station lettering with custom outlines | 2026-12-22 |
| [#795](https://github.com/kyleve/Stuff/pull/795) | refactor(subway-tile): require WebGL 2 for 3D previews and PNGs | 2026-12-21 |
| [#799](https://github.com/kyleve/Stuff/pull/799) | Compare affected tests on the Mac builder and verify full coverage nightly | 2026-12-21 |
| [#797](https://github.com/kyleve/Stuff/pull/797) | docs: reconcile December 21 Linear backlog audit | 2026-12-21 |
| [#798](https://github.com/kyleve/Stuff/pull/798) | perf(ci): assign intake suites and rebalance snapshot workers | 2026-12-21 |
| [#794](https://github.com/kyleve/Stuff/pull/794) | feat(subway-tile): reflect station and street lighting in sign materials | 2026-12-21 |
| [#793](https://github.com/kyleve/Stuff/pull/793) | feat(subway-tile): illuminate rollsigns and station panels | 2026-12-21 |
| [#792](https://github.com/kyleve/Stuff/pull/792) | fix(subway-tile): light the Breda displays behind their glass | 2026-12-21 |
| [#791](https://github.com/kyleve/Stuff/pull/791) | fix(subway-tile): light the BART train display through the windshield | 2026-12-21 |
| [#790](https://github.com/kyleve/Stuff/pull/790) | fix(subway-tile): even out MTA lighting and refine Muni signs and LEDs | 2026-12-21 |
| [#800](https://github.com/kyleve/Stuff/pull/800) | fix(where): let Locations cards scroll behind Elsewhere | 2026-12-21 |

## Module inventory

Counts cover tracked Swift files in documented production leaf Sources, Tests and SnapshotTests directories.
Test/support includes image-suite files; these are file counts, not executed tests. Comparison is against December 21.
The comparison maps the old roots to `Apple/Shared` and `Apple/Apps/Where` before comparing contents, so relocation alone is not a behavior change.
Changed means source/test/resource content changed, not full acceptance re-verification. Documentation is excluded from that comparison.

| Module | Source | Test/support | Image suite | Source/test/resource comparison |
| --- | ---: | ---: | ---: | --- |
| [BroadwayCatalog](Apple/Shared/Broadway/BroadwayCatalog/README.md) | 1 | 1 | 0 | Changed; bounded screening |
| [BroadwayCore](Apple/Shared/Broadway/BroadwayCore/README.md) | 22 | 14 | 0 | Unchanged after relocation |
| [BroadwayUI](Apple/Shared/Broadway/BroadwayUI/README.md) | 13 | 6 | 0 | Unchanged after relocation |
| [CreditKit](Apple/Shared/CreditKit/README.md) | 2 | 3 | 0 | Unchanged after relocation |
| [Flyover](Apple/Shared/Flyover/README.md) | 61 | 22 | 1 | Unchanged after relocation |
| [Inspector](Apple/Shared/Inspector/README.md) | 31 | 16 | 1 | Unchanged after relocation |
| [InstallerKit](Apple/Shared/InstallerKit/README.md) | 10 | 11 | 0 | Unchanged after relocation |
| [InstallerKitUI](Apple/Shared/InstallerKitUI/README.md) | 32 | 13 | 5 | Unchanged after relocation |
| [JournalKit](Apple/Shared/JournalKit/README.md) | 2 | 3 | 0 | Unchanged after relocation |
| [LifecycleKit](Apple/Shared/LifecycleKit/README.md) | 8 | 10 | 0 | Unchanged after relocation |
| [LifecycleKitUI](Apple/Shared/LifecycleKitUI/README.md) | 6 | 4 | 0 | Unchanged after relocation |
| [PeriscopeCore](Apple/Shared/Periscope/PeriscopeCore/README.md) | 53 | 49 | 0 | Unchanged after relocation |
| [PeriscopeMacros](Apple/Shared/Periscope/PeriscopeMacros/README.md) | 6 | 4 | 0 | Unchanged after relocation |
| [PeriscopeTools](Apple/Shared/Periscope/PeriscopeTools/README.md) | 33 | 28 | 1 | Unchanged after relocation |
| [PeriscopeUI](Apple/Shared/Periscope/PeriscopeUI/README.md) | 1 | 2 | 0 | Unchanged after relocation |
| [SnapshotKit](Apple/Shared/SnapshotKit/README.md) | 17 | 13 | 0 | Unchanged after relocation |
| [SnapshotKitTesting](Apple/Shared/SnapshotKitTesting/README.md) | 33 | 35 | 0 | Changed; bounded screening |
| [StuffTestHost](Apple/Shared/StuffTestHost/README.md) | 2 | 0 | 0 | Unchanged after relocation |
| [TestHostSupport](Apple/Shared/TestHostSupport/README.md) | 2 | 0 | 0 | Unchanged after relocation |
| [RegionKit](Apple/Apps/Where/RegionKit/README.md) | 22 | 15 | 0 | Changed; bounded screening |
| [RegionViewer](Apple/Apps/Where/RegionViewer/README.md) | 1 | 0 | 0 | Unchanged after relocation |
| [Where](Apple/Apps/Where/Where/README.md) | 9 | 7 | 0 | Unchanged after relocation |
| [WhereCore](Apple/Apps/Where/WhereCore/README.md) | 194 | 140 | 0 | Changed; bounded screening |
| [WhereCrashReporting](Apple/Apps/Where/WhereCrashReporting/README.md) | 3 | 2 | 0 | Unchanged after relocation |
| [WhereIntents](Apple/Apps/Where/WhereIntents/README.md) | 15 | 9 | 0 | Unchanged after relocation |
| [WherePresentation](Apple/Apps/Where/WherePresentation/README.md) | 8 | 5 | 0 | Unchanged after relocation |
| [WhereShareExtension](Apple/Apps/Where/WhereShareExtension/README.md) | 6 | 0 | 0 | Unchanged after relocation |
| [WhereUI](Apple/Apps/Where/WhereUI/README.md) | 503 | 250 | 76 | Changed; bounded screening |
| [WhereWidgetUI](Apple/Apps/Where/WhereWidgetUI/README.md) | 11 | 3 | 0 | Unchanged after relocation |
| [WhereWidgets](Apple/Apps/Where/WhereWidgets/README.md) | 10 | 0 | 0 | Unchanged after relocation |

**Totals:** 30 production leaf modules, **1,117 source files, 665 test/support files and 84 leaf image-suite files**.
December 21 totals were 30 / 1,115 / 665 / 84. Two unwired JournalBenchmark prototype sources remain excluded. Tools adds one image suite.
There are **1,078 reference PNGs**, compared with 1,059 on December 21. Image presence is not visual verification.
The shard plan validates **85 suites: 37 / 21 / 27 planned, zero intake**.

## Cross-cutting themes

- Policy removal and proposal completion are distinct. Full validation supersedes active selection without proving the original optimization or stack acceptance goals.
- A moved path does not establish a new defect or completion. Inventory comparisons account for the Apple/Web layout migration; historical source links retain their original paths.
- Guidance delivery and a launch smoke test have sufficient bounded evidence for closure. Device behavior, visual correctness, CloudKit and deployment require their own acceptance evidence.
- Open planning and implementation stacks remain open work. Daylight, derived presence, flight evidence, motion and Mr Review are not inferred complete from their plans or registrations.

## Checks and limits

Host: macOS. This PR changes only this Markdown report.

- `python3 -B -m Tools.Testing.tool_tests --language python --group CI --group Reports --group Testing`: 182 cases attempted, 181 passed initially. One grouped Swift-source discovery test could not write the sandboxed default Clang module cache. The same case passed with command-local `CLANG_MODULE_CACHE_PATH` and `SWIFT_MODULECACHE_PATH` under `/private/tmp`: **all 182 distinct cases passed across the initial run and focused retry**. No product change was needed.
- `python3 -B -m Tools.Testing.run_unittests .circleci/Tests`: **28 passed**. Total distinct host cases: **210**.
- `./snapshot-shards check`: passed, 85 suites with zero intake.
- Pinned Ruby 3.4.10 `./sync-agents --check`: passed, 60 instruction files and 13 owned skills; absent optional external skills and Claude links were explicitly skipped. Mise state and trust were command-local.
- Report inventory, local links, complete diff against current main and `git diff --check` checked before publication.

No `./test`, architecture execution, SwiftFormat, simulator, rendered-image review, browser walkthrough, physical-device, VoiceOver, CloudKit or performance run was performed for this documentation-only change.
Historical PR tests are attributed evidence, not fresh executions. There is no remaining Linear access blocker.
The verification limit is selective static screening rather than fresh acceptance testing of the entire backlog.
The PR will receive the current full CI policy; local host checks do not establish completion of that hosted run.
