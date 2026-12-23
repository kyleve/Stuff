# Repository architecture

An edit to a Flyover color passed all 17 Flyover unit tests and broke a temporary InstallerKit test. Only the target branch contained the reader. In [the last trial on #814](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped), the scheduler omitted that test. A build that would have rejected the import had no way to help once the scheduler had skipped the build.

First give every PR and main push the full suite. Then make the way we build and test each part of the repository say what it depends on. A new tool should be easy to place, run and change even if we never skip a test.

## Planning checkpoint

December 23, 2026. The owner requested the full-suite reset, research, questions and disposable prototypes in this directory. Start from main at `04ee60039` on `codex/repo-architecture`. Leave the PR open. **Do not land the reset by itself.** The owner expects renewed selection before merge. Later production changes require a separate request.

Inspected the two previous PRs, the current test and release entry points, the protected checks and [STU-407](https://linear.app/kve/issue/STU-407). Reviewed [01](01-full-suite.md) and [02](02-boundaries.md). Next, execute the reset starting with automatic archives. Link the published work back to Linear. Keep the other branches untouched.

## User stories

| ID | What changes |
| --- | --- |
| US-01 | A contributor can run a quick named check locally and know a PR gets complete validation, even halfway up a stack. |
| US-02 | An app maintainer can trace what a change does to a generated resource, a test and a publication without guessing which caller owns each decision. |
| US-03 | A tool author can add one dependency through a normal module interface and verify the consequences locally and in CI. |

## Requirements

| ID | Outcome | Stories | Delivery |
| --- | --- | --- | --- |
| R-01 | Delete automatic test avoidance. Every PR and main push runs the full applicable suite and reports failures. Preserve explicit scopes and run all native checks and models by default. | US-01 | [01](01-full-suite.md) |
| R-02 | Preserve the required checks and current validation providers. Build each enabled app present on main on every push, preserving release authority and freshness. | US-01, US-02 | [01](01-full-suite.md) |
| R-03 | Inventory languages, runtime and development products, generators, tests, data and CI. Distinguish actual dependencies from proposed boundaries. | US-02, US-03 | [02](02-boundaries.md) |
| R-04 | Evaluate other repositories, existing build tools, Python and Ruby packages, consolidation and the layout in #818 with concrete counterexamples. | US-03 | [02](02-boundaries.md) |
| R-05 | Propose a staged architecture for tools, InstallerKit, Flyover, RegionKit, remaining Mac work on CircleCI and granular selection. Include a way to reject unsafe omissions. | US-01–03 | [02](02-boundaries.md) and resulting outlines |

## Not required and explicitly avoided

- X-01. Keep the redesigned selector, packaging and product moves out of production in this pass. No requirement to preserve the old selector's API or either scripting language.
- X-02. Leave branch protection and release credentials alone. Never perform live signing, release or deployment as part of these checks. No merges or modifications to #814 or #818.
- X-03. Do not make the layout PR a prerequisite or copy the experimental selector. The research must stand on current main.

## Discovery

[The experiment](https://github.com/kyleve/Stuff/pull/814) at `234062e86` and [the separate layout](https://github.com/kyleve/Stuff/pull/818) at `56df6b148` are both open. The latter deliberately preserves old CI behavior. The [prior plan](../2026-12-22-repository-ownership/README.md) records the historical rollout. This series replaces its assumptions about selection and keeping verification of skips.

An early independent architecture review traced the stylesheet and a new Python tool invoked by Ruby. The existing scanner can follow a literal module name and lose the same call when Ruby joins the parts of its name. The installer snapshot cache keys only a subset of possible inputs. Even running every snapshot could exercise old HTML. The signed archive planner imports the same graph as the test command. Removing those two callers first makes it possible to delete the inference code without replacing it.

## Research and evidence

- [#814's lessons](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/LESSONS.md) distinguish finding dependencies from traversing them. [02](02-boundaries.md) tests whether ordinary package boundaries change that cost.
- [STU-409](https://linear.app/kve/issue/STU-409) records a real upper-PR failure. [GitHub stacks](https://docs.github.com/en/pull-requests/reference/stacked-pull-requests) and [CircleCI pipeline values](https://circleci.com/docs/guides/orchestrate/pipeline-variables/) distinguish the target of a stack from the branch immediately below a PR. [01](01-full-suite.md#what-does-an-upper-pr-test) covers the observed parent chain.
- Branch protection on December 23 binds five names to GitHub Actions and one to CircleCI. Moving jobs by name would leave required checks pending. Keep this migration separate.

## Execution order and planning horizon

1. [Run the full suite](01-full-suite.md) establishes a simple baseline and a way to verify coverage.
2. [Test the boundaries](02-boundaries.md) compares designs against the same examples. Its findings determine the next planning horizon. Record later delivery outlines and their refinement triggers before handoff.

## Shared decisions

The owner chose the scope in Q-01 through Q-03 and Q-06 through Q-07 on December 23. The full run is the control for future comparisons. Retain actual execution and cost data. No skipped work earns a savings estimate in this baseline.

## Questions and resolutions

| ID | Decision | Status, source and integration |
| --- | --- | --- |
| Q-01 | What triggers full validation? | Closed after review December 23. Owner answer. Every PR including upper PRs, every main push, no separate feature pushes. See R-01 and 01. |
| Q-02 | What ships in this pass? | Closed after review December 23. Owner answer. Reset for review, research, trials and plans only. See X-01 and the checkpoint. |
| Q-03 | What should a local invocation do? | Closed after review December 23. Owner answer. Full native and models by default, preserve explicit scopes. See R-01 and 01. |
| Q-04 | Which packages and tools expose useful dependencies? | Open. [02](02-boundaries.md) compares actual installs and build metadata. Blocks later adoption only. |
| Q-05 | Can an undeclared reader still fail silently? | Open. [02](02-boundaries.md) replays the stylesheet and computed invocation. Blocks future skips only. |
| Q-06 | Where do the Macs run? | Closed after review December 23. Owner answer. Keep the split for the reset, plan the remaining migration to CircleCI. See R-02 and R-05. |
| Q-07 | What happens to automatic archives? | Closed after review December 23. Owner answer. Build every eligible app on each main push. See R-02 and 01. |

## Plan review

Reviewed the series and both executable plans December 23 against `04ee60039`. The independent architecture pass exposed the cache and archive coupling. An independent reader needed the exact scope of pushes, stack parents and the optional read example. Expanded and reread both pages. An independent technical reviewer caught an incorrect parent label, manual checks with the same name and a render test that could miss stale bundled HTML. Checked the two merge commits, separated manual checks and added a target-level guard. The reviewer confirmed the fixes. Added the suggested clean and contaminated package trials and queued workflow comparison. Local links checked. Both plans ready. This establishes design readiness only.

## Review and delivery

Revision `b3c7b84e-a681-45fb-9e01-49b79478a0e0` covers 01 and 02. Publication pending.
