# Repository layout and test ownership

A stylesheet in the installer website can change an iOS snapshot. A stylesheet in Flyover’s website cannot. Putting both sites in `Web/` should make them easier to find while keeping that distinction visible to developers and CI.

A contributor should be able to create a conventional module, register it with its build system and ask `./test` what will run. An unknown owner means a warning and full validation. If a proposed skip would omit a known consumer, the PR must stop even when the full suite passes. The weekly audit should tell us how often that happened and which cases are worth fixing.

[STU-407](https://linear.app/kve/issue/STU-407) tracks this proposal. It follows the [shared selection rollout](../2026-12-21-shared-test-selection/README.md) and [#807](https://github.com/kyleve/Stuff/pull/807). Their verification and rollout records stay with those changes.

## Execution order

| Phase | What a contributor gets |
| --- | --- |
| [01 · Explain ownership](01-explain-ownership.md) | See the consumer chain, catch unsafe omissions and record why CI widened. Existing coverage remains the minimum. |
| [02 · Bring the sites together](02-web-workspaces.md) | Find all three sites in `Web/` without changing deployed URLs, app resources or test coverage. |
| [03 · Group developer tools](03-developer-tools.md) | Find related commands and tests. Measure which executable edits could safely select fewer tests. |
| [04 · Organize Apple code and specifications](04-apple-and-specifications.md) | Navigate apps and shared libraries consistently. Keep the same test graph and model inventory. |
| [05 · Retire redundant rules](05-weekly-audit.md) | Enable proven reductions and remove duplicate rules. See avoidance and fallbacks every week and review safe fixes separately. |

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

## Review focus

- [When a declaration is justified](01-explain-ownership.md#when-a-declaration-is-justified) — Can a new module inherit correct coverage without copying dependencies into another file?
- [Which findings stop a PR](01-explain-ownership.md#which-findings-stop-a-pr) — Can both providers see an unsafe omission before a skip?
- [What counts as avoided work](05-weekly-audit.md#what-counts-as-avoided-work) — Can a retry or a missing report make avoidance look better than it was?

## Planning checkpoint

- Updated 2026-12-22 against main `427dd0db6` and the pending classifier on #807 at `3df6e794e`.
- Operation is a new proposal requested by the owner on December 22. The request covers the five phases above, including explanations, failure recording, ownership audits and weekly follow-up. Implementation awaits a new request.
- Discovery, [policy answers](#questions-and-resolutions) and [review](#plan-review) are recorded. [STU-407](https://linear.app/kve/issue/STU-407) is selected.
- Handoff at [planning PR #808](https://github.com/kyleve/Stuff/pull/808). Await an execution request. Begin with the [phase 01 resume point](01-explain-ownership.md#resume-point), reconciling the landed classifier, PR feedback and current checkout.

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

## Not required and explicitly avoided

| ID | Boundary |
| --- | --- |
| X-01 | Avoid a second hand-maintained dependency graph, per-module jobs, executable configuration or allowing a local declaration to disable a check. |
| X-02 | No change to product behavior, identities, bundle names, deployment URLs, signing policy, snapshot expectations or protocol semantics. |
| X-03 | No blanket exemption for a directory, executable, mixed change or missing evidence. Preserve named models and both sides of moves. |
| X-04 | No spending threshold, speculative dollar savings, new paid controls for the weekly report, automatic merge or fixes bundled into the report PR. |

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

[CircleCI setup](../../.circleci/config.yml) checks out only `Tools` and `.circleci`. Linux can inspect pinned Git objects but cannot depend on a complete working tree or SwiftPM. The Mac owns native selection. [The verifier](../../.circleci/verify_coverage.py) proves what ran. [The report reader](../../Tools/ci_cost_selection.py) currently reduces that proof to a scope label. If #807 lands, follow the same reader under `Tools/Reports/`.

These are repository contracts. No external product claims or external research are required. Use the pins in [mise](../../.mise.toml), [Xcode](../../.xcode-version) and the lockfiles at execution time. Deterministic comparisons and identity checks cover the proposed read-only decisions. No new coordination protocol is planned. Reassess with the protocol skill before introducing mutable shared state or changing a modeled guarantee.

## Planning horizon

Detail 01 and 02 now. The selector and three web consumers are inspectable today. The tool split depends on the first ownership inventory, the Apple move depends on a verified migration pattern and the weekly cutover depends on actual records. Refine the same numbered files at their triggers. Require accepted predecessors before execution. Preserve paths and decisions through refinement.

## Shared decisions

The owner selected the five-phase order and inference-first ownership on December 22. Grouping sites helps discovery. Keeping only a central list would repeat the problem when a new site appears. Putting a declaration in every directory would duplicate build metadata. Prefer inferred edges, a small number of additive exceptions and one shared policy that decides how to run checks.

During migration, keep the existing decision as a coverage floor and compare the new result on the same inputs. Every move includes its callers, documentation, tests and rollback. The policy changes separately from mechanical moves. Refresh links in active plans when their targets move and preserve historical evidence with commit links.

## Questions and resolutions

### Q-01

**How far should weekly remediation go?** The owner answered on 2026-12-22 that a clear cause should also produce a separate fix PR. This settles R-08 in [phase 05](05-weekly-audit.md#when-to-prepare-a-fix). It supersedes a report-only interpretation. Status is `closed` after integration and review on 2026-12-22. No remaining blocker.

### Q-02

**Which ownership findings should block?** The owner answered on 2026-12-22 that gaps should warn, invalid declarations and unsafe skips should block, and uncertainty must keep full coverage. This settles R-03 and R-04 in [phase 01](01-explain-ownership.md#which-findings-stop-a-pr) and [phase 05](05-weekly-audit.md). Status is `closed` after integration and review on 2026-12-22. No remaining blocker.

## Plan review

- Readability, 2026-12-22 at `427dd0db6` — A fresh reader reviewed each of the five pages independently before the overview. They found ambiguity in the blocking rule, executable cutover, project layout and retry accounting. New installer, Where and retry examples and a clearer phase boundary resolved these issues on a second read of all six pages.
- Technical review, 2026-12-22 at `427dd0db6` with #807 at `3df6e794e` — A separate reviewer checked the five-phase dependency chain, scope and execution detail in 01 and 02. A generic full fallback could hide a Mac-only violation. Documentation reuse could overlook an inherited declaration. The editor move missed a publishing dependency. The revised plans specify the required failure paths, both merge trees, publication root and regression checks. The reader and technical reviewer rechecked 01 and 02. Clarified the Node pin and separated scheduled follow-up from pre-merge checks.
- Phases 01 and 02 are ready in dependency order. Phases 03–05 are selected outlines pending their respective evidence. No unresolved question blocks the current horizon.
- Verification covers proposal consistency, referenced sources, relative links, heading anchors, dependencies, guidance and the documentation-only preview. It does not validate the proposed tooling, future workflow results or future automation. Only the existing graph was timed.

## Review and delivery

Initial proposal **Repository layout and test ownership** · `ea1f0eb1-19a9-4f72-b0c3-49ebce3ae8ec` · phases 01, 02, 03, 04 and 05. [Planning PR #808](https://github.com/kyleve/Stuff/pull/808) contains the [reviewed proposal](https://github.com/kyleve/Stuff/tree/1557ed770c36d0ccd8476fe089d7766f1c7e9f36/Plans/2026-12-22-repository-ownership). Record the implementing PR and adopted revision with each phase. Continue this series in its open PR, linking back after merge.

## Outcome

Planning only. No implementation, automation changes or repository moves have started.
