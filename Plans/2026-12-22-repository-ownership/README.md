# Repository layout and test ownership

A stylesheet in the installer website can change an iOS snapshot. A stylesheet in Flyover’s website cannot. Putting both sites in `Web/` should make them easier to find while keeping that distinction visible to developers and CI.

A contributor should be able to create a conventional module, register it with its build system and ask `./test` what will run. An unknown owner means a warning and full validation. If a proposed skip would omit a known consumer, the PR must stop even when the full suite passes. The weekly audit should tell us how often that happened and which cases are worth fixing.

[STU-407](https://linear.app/kve/issue/STU-407) tracks this proposal. It follows the [shared selection rollout](../2026-12-21-shared-test-selection/README.md) and [#807](https://github.com/kyleve/Stuff/pull/807). Their verification and rollout records stay with those changes.

## Execution order

| Phase | What a contributor gets |
| --- | --- |
| [01 · Explain ownership](01-explain-ownership.md) | See each suite, command, environment and job. Compare assignments and record why CI widened. Existing coverage remains the minimum. |
| [02 · Bring the sites together](02-web-workspaces.md) | Group the sites in `Web/`. Separate web checks from browser work and remove accidental repeats. |
| [03 · Group developer tools](03-developer-tools.md) | Make tool suites individually selectable. Measure candidates for Linux and narrower executable rules. |
| [04 · Organize Apple code and specifications](04-apple-and-specifications.md) | Keep the same test graph and model inventory through the Apple move. Verify hosted iOS work stays on CircleCI. |
| [05 · Retire redundant rules](05-weekly-audit.md) | Adopt proven job assignments and retire duplicate rules. Track avoidance, fallbacks and follow-up fixes. |

## What the layout tells us

Proposed destinations are illustrative. Keep public commands at the root. Keep module tests, resources and snapshots beside their sources.

```text
Apple/Apps/Where/         Apple/Shared/Flyover/
Apple/Apps/MrReview/      (when present on main)
Web/Flyover/              Web/InstallerKit/       Web/SubwayMosaic/
Tools/CI/                 Tools/Flyover/          Tools/Reports/
Specifications/Where/
```

A root tells a reader where to start looking. It cannot prove that an input has only one consumer. The following examples use the proposed paths and show the extra checks that distinguish them. Standard validation and publication gates are omitted.

| Example edit | Where ownership comes from | What must survive |
| --- | --- | --- |
| `Apple/Shared/Flyover/Sources/…` | SwiftPM and Tuist reverse dependencies | Every affected native consumer |
| `Web/Flyover/src/…` | npm workspace and shell builder | Web tests and the command that builds the real shell |
| `Web/InstallerKit/src/…` | Workspace plus generated HTML fixtures | Web checks and `ToolsSnapshotTests` |
| `Tools/Reports/…` | Module convention and test discovery | Tool checks, including fixtures shared with CircleCI |
| Unrecognized build input | No complete ownership proof | Full validation, a warning and a recorded reason |

## Which tests belong to which job?

Start with what every changed input requires. Combine those checks before choosing jobs. One job can run several suites, and the same suite can have several reasons to run. The plan should explain both directions, from a path to its checks and from a job to the tests it actually covers.

For example, I replayed two regular file edits against [the classifier on #807](https://github.com/kyleve/Stuff/blob/3df6e794e9e8fae66aff4bad24bed82bd2e62470/Tools/ci_changes.py#L211-L239). The combined case is an illustrative diff, not a hosted run. The comparison assumes no other consumers.

| Input | #807 selects | Proposed after verification |
| --- | --- | --- |
| Flyover `src/styles/base.css` | Lint, Tools, Web | Lint, Tools, Web |
| `.bumper/Tests/WhereProjectRulesTests.swift` | Lint, Tools, Bumper | Lint, Tools, Bumper |
| Both files | All five GitHub workers plus native CI | Lint, Tools, Web and Bumper |

The current classifier looks for a single category covering both edits. The proposal combines each suite once per required environment. Adding a Swift input that requires iOS tests adds **CircleCI** coverage. An uncertain input still widens the run.

**CircleCI owns hosted iOS execution.** The owner relies on its prompt Xcode updates. The provider is a requirement alongside the toolchain and simulator runtime. An available GitHub Mac cannot substitute for CircleCI, even on retries or a full fallback. Keep local `./test` working on developer Macs.

## Review focus

- [Suite inventory and assignments](01-explain-ownership.md#map-suites-to-workers) — Does every selected suite have one eligible execution in each intended environment, including after mixed edits?
- [When a declaration is justified](01-explain-ownership.md#when-a-declaration-is-justified) — Can a new module inherit correct coverage without copying dependencies into another file?
- [Which findings stop a PR](01-explain-ownership.md#which-findings-stop-a-pr) — Can both providers see an unsafe omission before a skip?
- [What counts as avoided work](05-weekly-audit.md#what-counts-as-avoided-work) — Can a retry or a missing report make avoidance look better than it was?

## Planning checkpoint

- Updated 2026-12-22 against main `427dd0db6` and the classifier on #807 at `3df6e794e`, merged as `f1138923d`.
- Revised the five-phase proposal from `8f1556edb` on [#808](https://github.com/kyleve/Stuff/pull/808). On December 22 the owner approved inventorying and reorganizing CI jobs and required iOS CI to stay on CircleCI. The owner authorized phases 01 and 02 on 2026-12-22.
- Discovery, [policy answers](#questions-and-resolutions) and [review](#plan-review) are recorded. [STU-407](https://linear.app/kve/issue/STU-407) is selected.
- Integrated [Q-03](#q-03) across all five phases. [01](01-explain-ownership.md#outcome) and [02](02-web-workspaces.md#outcome) are implemented and reviewed on [#808](https://github.com/kyleve/Stuff/pull/808). The coordinator integrated all moves, the site_inventory agent prepared the web job changes, and iosproof checked the fixtures and timing. Check final hosted results before landing. The first ordinary PR and changed-main nightly still need inspection after merge. Phases 03–05 await refinement and authorization.

## User stories

| ID | Story |
| --- | --- |
| US-01 | As a contributor I can discover an owner, add a module and inspect a proposed or actual diff before paying for CI. |
| US-02 | As a maintainer I can reorganize a product without losing an indirect test, a command or a deployment input. |
| US-03 | As a reviewer I can distinguish an honest gap from an unsafe omission and trust a passing check after a retry or merge. |
| US-04 | As the person paying for CI I can see why a check was expensive, how much work actually ran and whether there is a reproducible fix. |

## Requirements

| ID | Required outcome | Story | Delivery |
| --- | --- | --- | --- |
| R-01 | Infer owners from authoritative inputs first. Local exceptions add missing consumers. New conventional modules need no CI entry. | US-01 | [01](01-explain-ownership.md), [05](05-weekly-audit.md) |
| R-02 | Explain paths, chains, selected and omitted work and uncertainty in readable text and versioned JSON. | US-01 | [01](01-explain-ownership.md) |
| R-03 | Preserve safe fallback, pinned comparisons, manual full runs, nightly coverage, verified reuse and publication gates. Warn on gaps and block invalid policy or unsafe skips. | US-03 | [01](01-explain-ownership.md), [05](05-weekly-audit.md) and every move |
| R-04 | Record decision failures early, keep execution proof separate and audit ownership cheaply. | US-03, US-04 | [01](01-explain-ownership.md), [05](05-weekly-audit.md) |
| R-05 | Consolidate the sites with stable output and all consumers intact. | US-02 | [02](02-web-workspaces.md) |
| R-06 | Group tools by responsibility, preserve entry points and verify any narrower executable rule. | US-01, US-02 | [03](03-developer-tools.md) |
| R-07 | Separate Apple apps, libraries and specifications without changing build, test or distribution behavior. | US-02 | [04](04-apple-and-specifications.md) |
| R-08 | Retire only proven duplicates. Extend weekly PR economics with measured avoidance, recurring causes and separate reproducible fix PRs. | US-03, US-04 | [05](05-weekly-audit.md) |
| R-09 | Discover logical suites and map each to a command, required environment, assigned job and result. Detect missing and duplicate executions. | US-01, US-03 | [01](01-explain-ownership.md) through [05](05-weekly-audit.md) |
| R-10 | Keep all hosted iOS execution on CircleCI. Evaluate other job groupings using coverage, elapsed time, setup cost and runner availability. | US-02, US-03, US-04 | [01](01-explain-ownership.md), [02](02-web-workspaces.md), [03](03-developer-tools.md), [04](04-apple-and-specifications.md), [05](05-weekly-audit.md) |

## Not required and explicitly avoided

| ID | Boundary |
| --- | --- |
| X-01 | Avoid a second hand-maintained dependency graph, per-module jobs, executable configuration or allowing a local declaration to disable a check. |
| X-02 | No change to product behavior, identities, bundle names, deployment URLs, signing policy, snapshot expectations or protocol semantics. |
| X-03 | No blanket exemption for a directory, executable, mixed change or missing evidence. Preserve named models and both sides of moves. |
| X-04 | No spending threshold, speculative dollar savings, new paid controls for the weekly report, automatic merge or fixes bundled into the report PR. |
| X-05 | No iOS execution on GitHub or substitute provider, even if CircleCI is unavailable. Avoid a dedicated job per suite and keep required check names stable. |

## Discovery and research

### Why start with evidence?

On [main at 427dd0db6](https://github.com/kyleve/Stuff/tree/427dd0db6d81da9d8bdb490241dda7959b444901), [SwiftPM and Tuist selection](../../Tools/test_selection.py) already maps native roots to bundles. [The three npm workspaces](../../package.json) still sit at three different depths. [The installer fixture cache](../../.circleci/installer_snapshot_fixture.py) covers the website only because its parent directory is an input. A move can quietly break invalidation even if every import still resolves.

The [#807 replay](https://github.com/kyleve/Stuff/pull/807) found 28 candidates across 421 first-parent changes. Pinned checks narrowed 24 and kept four full when installer data was missing. The proposed phases retain that caution. Replayed selections measure scope, not billed savings.

### How expensive is an ownership check?

On December 22, five consecutive local passes on the same Mac at `427dd0db6` covered 4,488 tracked paths and 30 logical iOS bundles. Each pass listed tracked names with `git ls-files -z`, rebuilt the graph from `read_package` and `read_projects`, read registered artwork, ran `validate_shortcuts` and called `Graph.select` once with all paths. Wall time came from Python’s monotonic performance counter.

| Existing operation | Median of five |
| --- | ---: |
| List paths | 11.2 ms |
| Build graph and load artwork | 185.3 ms |
| Check shortcut overlap | 0.4 ms |
| Select the combined diff | 186.0 ms |
| Entire pass | 381.7 ms |

The first total was 697.1 ms. These are independent medians. A combined selection can hide individual gaps. The sample excludes per-file explanations, history reads, new declarations, checkout and runner startup. It supports one indexed walk with a reused graph. [Phase 01](01-explain-ownership.md#acceptance-and-verification) measures the real audit before rollout.

### Existing boundaries

[CircleCI setup](../../.circleci/config.yml) checks out only `Tools` and `.circleci`. Linux can inspect pinned Git objects but cannot depend on a complete working tree or SwiftPM. The Mac owns native selection. [The verifier](../../.circleci/verify_coverage.py) proves what ran. [The report reader](../../Tools/Reports/ci_cost_selection.py) currently reduces that proof to a scope label.

These are repository contracts. No external product claims or external research are required. Use the pins in [mise](../../.mise.toml), [Xcode](../../.xcode-version) and the lockfiles at execution time. Deterministic comparisons and identity checks cover the proposed read-only decisions. No new coordination protocol is planned. Reassess with the protocol skill before introducing mutable shared state or changing a modeled guarantee.

## Planning horizon

Detail 01 and 02 now. The selector and three web consumers are inspectable today. The tool split depends on the first ownership inventory, the Apple move depends on a verified migration pattern and the weekly cutover depends on actual records. Refine the same numbered files at their triggers. Require accepted predecessors before execution. Preserve paths and decisions through refinement.

## Shared decisions

The owner selected the five-phase order and inference-first ownership on December 22. Grouping sites helps discovery. Keeping only a central list would repeat the problem when a new site appears. Putting a declaration in every directory would duplicate build metadata. Prefer inferred edges, a small number of additive exceptions and one shared policy that decides how to run checks.

During migration, keep the existing decision as a coverage floor and compare the new result on the same inputs. Every move includes its callers, documentation, tests and rollback. The policy changes separately from mechanical moves. Refresh links in active plans when their targets move and preserve historical evidence with commit links.

On 2026-12-22 the owner expanded the earlier focus on existing worker flags to include the commands inside each job. This replaces the assumption that current job boundaries are fixed. Keep required check identities stable. Compare assignments in 01. During each migration, remove verified repeats while covering the same suites in the same environments. Defer new skips and changes to worker groupings until 05. An extra job is justified only if measurements support the setup and maintenance cost.

## Questions and resolutions

### Q-01

**How far should weekly remediation go?** The owner answered on 2026-12-22 that a clear cause should also produce a separate fix PR. This settles R-08 in [phase 05](05-weekly-audit.md#when-to-prepare-a-fix). It supersedes a report-only interpretation. Status is `closed` after integration and review on 2026-12-22. No remaining blocker.

### Q-02

**Which ownership findings should block?** The owner answered on 2026-12-22 that gaps should warn, invalid declarations and unsafe skips should block, and uncertainty must keep full coverage. This settles R-03 and R-04 in [phase 01](01-explain-ownership.md#which-findings-stop-a-pr) and [phase 05](05-weekly-audit.md). Status is `closed` after integration and review on 2026-12-22. No remaining blocker.

### Q-03

**Should we revisit job boundaries, and where does iOS run?** On 2026-12-22 the owner approved mapping tests to jobs and cleaning up job boundaries, with CircleCI required for iOS because of its timely Xcode availability. R-09, R-10 and X-05 apply to the [suite inventory](01-explain-ownership.md#map-suites-to-workers), execution in 02–04 and [adoption in 05](05-weekly-audit.md#retire-one-rule-at-a-time). Status is `closed` after [review](#plan-review) on 2026-12-22. No remaining blocker.

## Plan review

- Readability, 2026-12-22 at `427dd0db6` — A fresh reader reviewed each of the five pages independently before the overview. They found ambiguity in the blocking rule, executable cutover, project layout and retry accounting. New installer, Where and retry examples and a clearer phase boundary resolved these issues on a second read of all six pages.
- Technical review, 2026-12-22 at `427dd0db6` with #807 at `3df6e794e` — A separate reviewer checked the five-phase dependency chain, scope and execution detail in 01 and 02. A generic full fallback could hide a Mac-only violation. Documentation reuse could overlook an inherited declaration. The editor move missed a publishing dependency. The revised plans specify the required failure paths, both merge trees, publication root and regression checks. The reader and technical reviewer rechecked 01 and 02. Clarified the Node pin and separated scheduled follow-up from pre-merge checks.
- Job assignment revision, 2026-12-22 against `8f1556edb` and the same source revisions — An independent reader found it unclear when duplicate calls would disappear or a browser split could ship. They rechecked all six pages after the Flyover example clarified what changes in 01, 02 and 05, then checked the handling of missing results.
- A separate technical reviewer checked all five phases and the overview. They found that a passing wrapper could hide a missing suite and a full CircleCI run could lose a setup violation. They rechecked the required results and failure cases, and the distinction between projected and measured browser costs. The final source check covered Playwright projects, pinned diffs with local manifests and the reuse callback. No outstanding findings for 01 or 02. Later phases remain outlines.
- Verification covers proposal consistency, referenced sources, relative links, heading anchors, dependencies, guidance and the documentation-only preview. It does not validate the proposed tooling, future workflow results or future automation. Only the existing graph was timed.

## Review and delivery

Current proposal **Map suites to CI jobs** · `6772d972-97c3-4486-8e26-ade02537ca3f` · [planning PR #808](https://github.com/kyleve/Stuff/pull/808) · phases 01–05. This revision adds explicit suite assignment and CircleCI ownership. [Implementation PR #808](https://github.com/kyleve/Stuff/pull/808) adopts this revision for 01 and 02.

Initial proposal **Repository layout and test ownership** · `ea1f0eb1-19a9-4f72-b0c3-49ebce3ae8ec` · phases 01, 02, 03, 04 and 05. [Planning PR #808](https://github.com/kyleve/Stuff/pull/808) contains the [reviewed proposal](https://github.com/kyleve/Stuff/tree/1557ed770c36d0ccd8476fe089d7766f1c7e9f36/Plans/2026-12-22-repository-ownership). Record the implementing PR and adopted revision with each phase. Continue this series in its open PR, linking back after merge.

## Outcome

Phases 01 and 02 are complete on the PR branch. Hosted iOS stays on CircleCI. A full nightly now assigns each web suite once. Further reductions and weekly reporting changes remain in 05. The coordinating agent owned local selection, integration and reporting on `codex/repository-ownership-plan` in worktree `8a1a`. The declarations, jobs and iosproof agents contributed Linux policy, GitHub execution checks and CircleCI verification respectively on this same branch. The site_inventory and phase1check agents checked the job inventory and release gates.
