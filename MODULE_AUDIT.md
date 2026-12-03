# Swift Module Audit Report

**Date:** December 2, 2026 (UTC; December 1 in America/Los_Angeles)
**Reviewed source:** `d3decb79d80ee045b70a4577ae5cccb028809a52`, current `main` when collected.
**Prior audit:** November 30, 2026, source `1de847312be56e9f513e2e6076fd76cc21806e60`, merged in [PR #630](https://github.com/kyleve/Stuff/pull/630).
**Status:** Source-window review and inventory refreshed; the weekly backlog pass is **blocked by Linear authentication**.

[Linear’s Stuff team](https://linear.app/kve/team/STU/all) owns actionable work under [BACKLOG.md](BACKLOG.md).
This report contains verification results and pointers, not a second backlog.
The date applies to the bounded source review below; it does not renew issue verification dates.

## Access and coverage

The pinned Linear CLI installed successfully, but both `team list --json` and the explicit
all-assignee/all-state issue list failed with `Workspace "kve" not found in credentials`.
`linear auth list` returned `No workspaces configured`. No issue records or comments were retrieved.
This is an authentication blocker, not an empty Triage queue or backlog.

Consequently, intake processing, area-by-area open-backlog verification, duplicate searches,
acceptance reconciliation and Linear writes remain incomplete. **0 issues created, updated or closed**
means no access, not that every issue remains valid or no work shipped.
The prior report's 358 total / 182 open issues and empty Triage queue are November 30 historical
observations only; they have not been recounted. Restored access must resume from that report's
backlog boundary, including current comments and archived history.

The original automation prompt names retired `TODOs.md` and `INBOX.md` files.
Current main's [todo-triage skill](.agents/skills/todo-triage/SKILL.md) uses Linear;
those files were not recreated. The automation's October memory is superseded for source-window
selection by the merged November 30 report. No unfinished matching audit PR was open at collection.
An isolated worktree preserves the unrelated original checkout.

## Changes since the previous audit

The reviewed range is `1de847312..d3decb79d`: six first-parent commits, 38 changed files.
GitHub merge metadata supplies the dates below. PR #624 was already included in the prior cutoff.

| PR | Merged (UTC) | Surface reviewed |
| --- | --- | --- |
| [#631](https://github.com/kyleve/Stuff/pull/631) | November 30 | Eight intake suites added to existing planned shards; no existing-suite moves. |
| [#629](https://github.com/kyleve/Stuff/pull/629) | November 30 | Review probe for navigation selection changes before mounting. |
| [#630](https://github.com/kyleve/Stuff/pull/630) | November 30 | Prior audit and its explicit verification limits. |
| [#547](https://github.com/kyleve/Stuff/pull/547) | November 30 | Device provenance, naming and action-attribution plans; no implementation in this merge. |
| [#632](https://github.com/kyleve/Stuff/pull/632) | November 30 | Destination suggestions from recorded visits, future stays and Home; shared grouping and mounted environment test probe. |
| [#633](https://github.com/kyleve/Stuff/pull/633) | December 1 | Onboarding backup staging progress, primary-region counting and empty-import handling. |

Only WhereCore and WhereUI changed Swift sources or tests in this range.
The other 26 leaf modules' Swift source/test content is unchanged; that comparison does not revalidate
all previously filed defects. No supported new defect was established in the reviewed change window.
Without live issue access, this pass makes no claim about whether new behavior satisfies an existing request.

## Verified scope and documentation

- **Destination history:** [ReportReader](Where/WhereCore/Sources/Reporting/ReportReader.swift) reads ordered primary regions,
  effective history and manual assertions in one snapshot through the supplied local day.
  [ElsewhereResolver](Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) shares catalog resolution with Elsewhere,
  preserves authoritative manual assertions and explicit GPS corrections, and excludes Other from named suggestions.
  Source tests cover previous years, the last local day, corrections and the existing Elsewhere projection.
- **Destination presentation:** [PlanningRegionSelectionModel](Where/WhereUI/Sources/Forecasting/PlanningRegionSelectionModel.swift)
  loads history while the destination picker is visible, observes committed changes and retains previous visits with a visible error
  after a failed refresh. Grouping removes duplicates and preserves saved primary order. Home retains its separate suggestion policy.
  Tests cover grouping, tracked-region changes and retained suggestions on failure. This is source inspection, not a fresh UI run.
- **Restore progress:** [BackupCoordinator](Where/WhereCore/Sources/Backup/BackupCoordinator.swift) includes primary regions in
  the archive record total and emits the final fraction after their batch is staged. That fraction precedes the transaction receipt,
  commit and cleanup. [OnboardingFlowModel](Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) consumes a bounded
  progress stream and waits for import completion; [OnboardingView](Where/WhereUI/Sources/Onboarding/OnboardingView.swift)
  distinguishes preparation, record progress and finishing. The paused-write test checks 50% before completion; Core tests cover
  primary-region counting and an empty archive. Existing committed-import recovery branches remain present.
- **Plan versus delivery:** [the device-attribution plan](Plans/2026-11-20-where-device-attribution/README.md) remains proposed work.
  Implementation PRs #573, #575 and #577 were open at collection. Main still declares backup format 8 and shared-data version 2;
  proposed version numbers in the plan are not current runtime behavior.
- **Documentation:** WhereCore and WhereUI READMEs already describe destination history and restore-progress semantics.
  The changed behavior remains consistent with the existing backup, recording-device and planning contracts.
  No additional module README or AGENTS correction was established, so no instruction files changed.
- **Tooling:** The focused CI-selection, test-selection, change-count and shard checks passed. Guidance validation and all
  28 leaf documentation pairs were checked. These are the only freshly executed verification claims.

Historical product validation belongs to its PR: #632 records 45 focused tests, 25 reference images,
three environment tests and a 3,081-test combined run; #633 records 28 selected unit tests and 36 onboarding snapshots.
Those results were read, not rerun here. No visual or navigation acceptance condition was closed.

## Module inventory

Counts cover tracked Swift files in documented production leaf modules. Test/support includes Swift files in
`Tests` and `SnapshotTests`; the image-suite column is a subset, not an additional test count.
Every row has both `README.md` and `AGENTS.md`. The comparison is against the prior audit source.
“Unchanged” establishes content equality in that scope, not a fresh behavior or issue-acceptance check.

| Module | Source | Test/support | Image suite | Verified comparison |
| --- | ---: | ---: | ---: | --- |
| [BroadwayCatalog](Shared/Broadway/BroadwayCatalog/README.md) | 1 | 1 | 0 | Unchanged Swift source/test content |
| [BroadwayCore](Shared/Broadway/BroadwayCore/README.md) | 23 | 15 | 0 | Unchanged Swift source/test content |
| [BroadwayUI](Shared/Broadway/BroadwayUI/README.md) | 9 | 5 | 0 | Unchanged Swift source/test content |
| [CreditKit](Shared/CreditKit/README.md) | 2 | 3 | 0 | Unchanged Swift source/test content |
| [Flyover](Shared/Flyover/README.md) | 61 | 22 | 1 | Unchanged Swift source/test content |
| [Inspector](Shared/Inspector/README.md) | 31 | 16 | 1 | Unchanged Swift source/test content |
| [InstallerKit](Shared/InstallerKit/README.md) | 10 | 11 | 0 | Unchanged Swift source/test content |
| [InstallerKitUI](Shared/InstallerKitUI/README.md) | 32 | 13 | 5 | Unchanged Swift source/test content |
| [JournalKit](Shared/JournalKit/README.md) | 2 | 3 | 0 | Unchanged Swift source/test content |
| [LifecycleKit](Shared/LifecycleKit/README.md) | 8 | 10 | 0 | Unchanged Swift source/test content |
| [LifecycleKitUI](Shared/LifecycleKitUI/README.md) | 6 | 4 | 0 | Unchanged Swift source/test content |
| [PeriscopeCore](Shared/Periscope/PeriscopeCore/README.md) | 53 | 49 | 0 | Unchanged Swift source/test content |
| [PeriscopeMacros](Shared/Periscope/PeriscopeMacros/README.md) | 6 | 4 | 0 | Unchanged Swift source/test content |
| [PeriscopeTools](Shared/Periscope/PeriscopeTools/README.md) | 33 | 28 | 1 | Unchanged Swift source/test content |
| [PeriscopeUI](Shared/Periscope/PeriscopeUI/README.md) | 1 | 2 | 0 | Unchanged Swift source/test content |
| [SnapshotKit](Shared/SnapshotKit/README.md) | 17 | 13 | 0 | Unchanged Swift source/test content |
| [SnapshotKitTesting](Shared/SnapshotKitTesting/README.md) | 33 | 35 | 0 | Unchanged Swift source/test content |
| [StuffTestHost](Shared/StuffTestHost/README.md) | 2 | 0 | 0 | Unchanged Swift source/test content |
| [TestHostSupport](Shared/TestHostSupport/README.md) | 2 | 0 | 0 | Unchanged Swift source/test content |
| [RegionKit](Where/RegionKit/README.md) | 17 | 14 | 0 | Unchanged Swift source/test content |
| [RegionViewer](Where/RegionViewer/README.md) | 1 | 0 | 0 | Unchanged Swift source/test content |
| [Where](Where/Where/README.md) | 9 | 6 | 0 | Unchanged Swift source/test content |
| [WhereCore](Where/WhereCore/README.md) | 191 | 137 | 0 | Changed; source/test review above |
| [WhereCrashReporting](Where/WhereCrashReporting/README.md) | 3 | 2 | 0 | Unchanged Swift source/test content |
| [WhereIntents](Where/WhereIntents/README.md) | 15 | 9 | 0 | Unchanged Swift source/test content |
| [WhereShareExtension](Where/WhereShareExtension/README.md) | 6 | 0 | 0 | Unchanged Swift source/test content |
| [WhereUI](Where/WhereUI/README.md) | 478 | 246 | 72 | Changed; source/test review above |
| [WhereWidgets](Where/WhereWidgets/README.md) | 10 | 0 | 0 | Unchanged Swift source/test content |

**Totals:** 28 leaf modules, **1,062 source files, 648 test/support files and 80 leaf image-suite files**, unchanged from November 30.
Tools contributes one additional image suite. Two unwired JournalBenchmark prototype sources are excluded from the production inventory.
There are **972 reference PNGs** (previously 970): WhereUI 835, InstallerKitUI 103, Tools 24, Flyover 5,
Inspector 3 and PeriscopeTools 2. The two additions are the destination picker and restoring-progress references.
Image presence does not establish visual correctness. The shard plan validates **81 suites: 32 / 24 / 25 + 0 intake**.
No fresh timing or rendering measurement was performed.

## Cross-cutting themes and historical issue pointers

- A committed snapshot keeps visit suggestions and tracked-region ordering consistent; projections remain read-only.
- Staged-record progress is distinct from a durable commit and completed recovery cleanup.
- Merged plans and open implementation PRs must remain separate from delivered behavior.
- Source/test equality and old acceptance evidence cannot substitute for current issue descriptions and comments.

The previous audit highlighted [STU-350](https://linear.app/kve/issue/STU-350) (observable ownership),
[STU-352](https://linear.app/kve/issue/STU-352) (UI extraction and physical Siri verification),
[STU-354](https://linear.app/kve/issue/STU-354) (arrival field validation), and
[STU-356](https://linear.app/kve/issue/STU-356)–[STU-360](https://linear.app/kve/issue/STU-360)
(data-preservation requirements). The merged attribution plan points to [STU-337](https://linear.app/kve/issue/STU-337).
These are historical navigation pointers only; their present states and acceptance conditions could not be read.

## Checks and limits

Host: macOS. This PR changes only this Markdown report.

- `PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=Tools/Tests python3 -m unittest test_ci_changes test_ci_workflows test_test_selection test_pr_change_counts test_snapshot_shards`: **96 passed**.
- `./snapshot-shards check`: passed, 81 suites with no intake.
- Installed pinned Ruby 3.4.10 executing `./sync-agents --check`: passed, 57 instruction files and 13 owned skills.
  Four optional external skills and 13 Claude skill links were absent; their layout checks were explicitly skipped by the validator.
- Tracked inventory, local report links, complete report diff and `git diff --check` checked before publication.

No `./test`, architecture execution, SwiftFormat, image rendering, browser walkthrough, physical-device,
VoiceOver, CloudKit or performance check was run for this Markdown-only change.
Tuist, Xcode and simulator checks remain unavailable in the skill's Linux environment; this run used the actual macOS host
without claiming those runtime checks. Linux portability findings were not reproduced or closed.
The locked Linear install reported six dependency advisories; applicability was not investigated and no dependency version changed.

**Remaining blocker:** restore the local Linear `kve` login, then process Triage and re-verify the complete open backlog
with completed/archived duplicate searches and comments before calling the weekly pass complete.
The November 30 backlog boundary remains the resumption point; this report's newer source cutoff does not skip that work.
