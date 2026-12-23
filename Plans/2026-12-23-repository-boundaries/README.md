# Repository boundaries and test coverage

A one-line edit to a Flyover color passed all 17 of its unit tests. In [the experiment on #814](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped), a temporary InstallerKit test on the target branch read the same stylesheet. It failed on the combined tree. The proposed scheduler never ran it. Discovering the import during an InstallerKit build would be too late.

Start by giving every bottom PR and main push the whole suite. Then make the way a module builds, runs and gets tested tell us which inputs it can consume. A future scheduler should be able to ask for a check by name and get the same result in a clean checkout.

## Planning checkpoint

Updated December 23, 2026 against `04ee60039`. The owner requested the reset, research and disposable prototypes as the unmerged foundation of a new stack. This series follows [STU-407](https://linear.app/kve/issue/STU-407), [the earlier ownership plan](../2026-12-22-repository-ownership/README.md) and [#814](https://github.com/kyleve/Stuff/pull/814). [#818](https://github.com/kyleve/Stuff/pull/818) at `56df6b148` moves the shipping host into `App/` and groups tool code under `Sources/` beside `Tests/`. Evaluate those conventions independently. No authorization to land this change, implement the proposed reorganizations or switch selection on.

The branch `codex/rebuild-repo-test-boundaries` is registered on `main`. Both proposals, the prior plans, branch protection and current callers have been inspected. Reviewed [01](01-run-every-test.md) and [02](02-boundary-trials.md) for execution. Start with archive planning and inventory. Record the evidence, link the new PR to Linear and refine the later outlines on review.

## User stories

| ID | Who needs what |
| --- | --- |
| US-01 | A contributor can use a small explicit local scope, then rely on complete coverage when a PR reaches the bottom of a stack. |
| US-02 | An app or site maintainer can identify the producer, consumers, tests and release path of an output before changing it. |
| US-03 | A tools maintainer can add a package and prove its dependencies with its real runner, without teaching a classifier another language. |

## Requirements

| ID | Required result | Story | Delivery |
| --- | --- | --- | --- |
| R-01 | Delete automatic test selection, reuse and skipped-work evidence. Validate every ordinary bottom PR and main push including documentation. Keep basic upper checks and the explicit PR opt-out. | US-01 | [01](01-run-every-test.md) |
| R-02 | Plain `./test` checks every model and runs host, architecture, unit and snapshot tests. Retain explicit scopes and artifact execution. | US-01 | [01](01-run-every-test.md) |
| R-03 | Keep signed publication separate. Plan an archive for every eligible app on main. Keep the existing validation providers in this step. | US-02 | [01](01-run-every-test.md) |
| R-04 | Inventory languages, products and responsibilities, including generators, checks, shared data, tools and publication. Compare real repositories and build tools. | US-02, US-03 | [02](02-boundary-trials.md) |
| R-05 | Try local Python and Ruby packages and reproduce the missing stylesheet reader. Explain what simpler structure can prevent and where full coverage must remain. | US-03 | [02](02-boundary-trials.md) |
| R-06 | Design explicit boundaries for developer tooling, InstallerKit, Flyover and RegionKit. Plan moving the remaining Mac jobs to CircleCI and eventual test selection. | US-01–03 | [02](02-boundary-trials.md), later outlines |

## Not required and explicitly avoided

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | No new skip decisions, production package conversions or repository moves in the base. | Assess them independently of the reset. |
| X-02 | No live signing, credentials, publication, branch protection edits or merges during verification. | Validation is independent of release authority. |
| X-03 | No requirement to retain old selector APIs, directory names or both tool languages. | Compatibility with the selector constrained #814. |

## Discovery

The old setup, Mac builder and Actions verifier each classified work. Even the signed archive planner imported the testing graph. A second inventory for the installer HTML cache could miss an input even when the right bundle ran. An independent architecture read traced the stylesheet example, a fourth workspace and a fourth app. It found callers that still need the Swift manifest reader for direct imports, grouped results and sharding. Keep those capabilities. Check the actual results of every shard and render the installer fixture fresh.

## Research and evidence

The [experiment record](02-boundary-trials.md) will link the measured inventory, trials, sources and implications. The [#814 lessons](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/LESSONS.md) distinguish 45 lines to walk the graph from the cost of inferring its edges.

## Execution order and planning horizon

1. [01 · Run every test](01-run-every-test.md) restores an independently useful baseline.
2. [02 · Test module boundaries](02-boundary-trials.md) evaluates candidate designs on disposable copies of the same source revision. Research is independent of running the hosted reset.

Detail these two deliveries now. Use the trial results to identify the smallest independently reviewable changes before detailing later work. No downstream work is authorized for execution.

## Shared decisions

The December 23 owner answers in [Questions and resolutions](#questions-and-resolutions) replace the selection, savings and rollout assumptions of #814. Keep the experiment and its history on that branch. Do not require #818 to merge.

## Questions and resolutions

| ID | Status | Decision and evidence | Effect and next action |
| --- | --- | --- | --- |
| Q-01 | closed | Owner, December 23. Implement the reset, publish a plan and research, keep later work to prototypes. | R-01–06, X-01–03. Scope verified in both deliveries. |
| Q-02 | closed | Owner, December 23. Bottom PRs and pushes to main run everything. Upper stacks keep basic checks. Keep `NO-CI` for PRs. | R-01. Integrated into the event table in 01. |
| Q-03 | closed | Owner, December 23. Plain `./test` runs all native tests and models. Keep explicit scopes. | R-02. 01 separates CI artifacts from local defaults. |
| Q-04 | open | What evidence would justify skipping a test? | R-05, R-06. Rehearse the target-only reader. Blocks future skips only. |
| Q-05 | open | Which conventions from #818 help actual packages? | R-04–06. Compare both trees and real installs before recommending moves. |
| Q-06 | closed | Owner, December 23. Archive every eligible app on main. Keep existing validation providers during the reset. Plan remaining Mac migration separately. | R-03, R-06. 01 covers the unprivileged planner and unchanged providers. |

## Plan review

Reviewed December 23 against `04ee60039`, #814 at `234062e86` and #818 at `56df6b148`. Both numbered plans are ready. This is a design review. Execution evidence will follow.

- An independent reader asked why the installer checks a different revision. Added the README-only example, identified both layouts and distinguished files supplied to the trials from files the process can access. The reader rechecked the revised examples.
- A separate technical reviewer checked the source, trials and required contexts. We corrected cancellation of consecutive main pushes, required a positive model result, kept upper lint, specified the fresh fixture build and recorded the cost of compiling on idle days. The reviewer confirmed the revised plan. Q-01, Q-02, Q-03 and Q-06 were integrated and closed after these checks.

## Review and delivery

Revision `6f1f72e0-a81f-455c-9fd7-27ae8f5392a9`. Publication pending.
