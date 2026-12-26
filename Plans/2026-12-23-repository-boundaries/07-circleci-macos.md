# 07 · Put the remaining Mac validation on CircleCI

- Status: outline
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md)
- Shared context: [Overview](README.md)

## Summary

Some required checks still depend on GitHub’s Mac runners even though CircleCI already runs the iOS suite.

1. **Run the remaining Mac checks on CircleCI.** Verify the same failures reach the required checks before retiring any GitHub job.
2. **Keep the same coverage at each stack position.** Upper PRs still get guidance and lint without starting a simulator.
3. **Keep signing credentials out of PR validation.** Both installer preflights must work without them.

## What happens to a stacked PR?

In a two-PR stack, the proposed placement preserves [the existing coverage](01-run-every-test.md#how-it-works).

| PR | Base | Validation after the move |
| --- | --- | --- |
| A, bottom | `main` | Full checks, including the CircleCI Mac and simulator jobs |
| B, upper | A’s branch | Guidance and lint only. A CircleCI Mac can lint Xcode string catalogs without starting the simulator. |

Once B targets main, it gets the same coverage as A. A PR title containing `NO-CI` opts out of all validation at either position.

## Proposed placement

Move providers separately from test selection so we can attribute cost and coverage differences to the move.

| Today | Proposed destination | Evidence before retiring the old job |
| --- | --- | --- |
| GitHub `Lint & Formatting` | Put portable guidance and lint on Linux where output matches. Run Xcode-sensitive checks on a small CircleCI Mac, including upper PRs. | Same failures on bad catalogs, symbols, attribution and guidance. Check actual upper PR event delivery. |
| GitHub `Repository tools`, which feeds the required `Tool Tests` status | Keep portable package tests, GIS, CircleCI Python tests and model checks on Linux when verified. Run SwiftSyntax, Ruby tests invoking Apple tools, simulator fixtures and other Mac-only checks on CircleCI. | Same discovered case IDs, outcomes and required environments. Keep the complete job on CircleCI Mac if the split loses coverage. |
| GitHub `Bumper Bowling` | CircleCI Mac using the pinned Swift toolchain | Rule, configuration and mutation failures reach the required status. |
| GitHub `Build & Test (macOS)` | CircleCI Mac with the host suites, optional Catalyst build and both unsigned preflights | Exercise current and proposed controllers against the exact PR source. Leave the signing context off. |
| Existing iOS and browser workers | Keep on CircleCI | Stable snapshot images, grouped results, browser projects and coverage verification. |

Keep GitHub Linux for the current web lint, provider orchestration, trusted release decisions and Pages. Keep the scheduled audience builds, unsigned capture and signed archives separate on CircleCI. Share ordinary download caches only where permitted. Never import a PR's tools or caches into a privileged job.

## A baseline for the first move

In [the first hosted tool job](https://github.com/kyleve/Stuff/actions/runs/51446377903/job/158976464018), npm took 60 seconds and Bundler took 47. Running the Python and Ruby suites took another 8 minutes 21 seconds. The GIS environment, CircleCI helper tests and snapshot plan ran separately in that job. The [model checks](https://github.com/kyleve/Stuff/actions/runs/51446377903/job/158976463975) ran in parallel on Linux in 2 minutes 59 seconds.

Measure the complete repository tools job on CircleCI Mac as a baseline. Then try the Linux and Mac split. Compare the same revision, suite identities, tool versions and installation steps. Measure cold and warm installs separately. A faster machine can change test time without improving setup. A saving on this job can leave the total wait unchanged if the simulator tests finish last. One run is a starting point for that comparison.

### How do we know the host checks came across?

The [current Mac step](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/.github/workflows/ci.yml#L159-L167) names Periscope macros. It also checks CreditKit attribution and Where backup upgrades. [06a](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip) makes all three calls explicit. Compare the checks that ran on each side of the provider move. Force a failure in each and verify the required status fails. Check that a missing result cannot turn it green. Keep the Flyover command test on the web worker and the separate Mr Review host tests when present.

Take baseline measurements now. Use [independent execution](README.md#what-can-a-selector-request) when moving checks between jobs. Keep any remaining coupled group intact until we can account for all its results.

### Which checks actually require a Mac?

Sharing a job with SwiftSyntax does not prove a tool test needs Xcode. Trace each candidate from setup through test discovery on the real job. If only a wrapper needs Apple tools, separate that setup first. Run the proposed portable group on Linux without Mac-only tooling. Compare test IDs, skips, failures and artifacts with the same revision on macOS. Break a covered case and require the same failing status. Leave a group together on CircleCI macOS if the split loses coverage or depends on a new list of exceptions.

## How to change required checks

The [six current contexts](01-run-every-test.md#how-it-works) are real merge requirements. Record the owning app and exact names. Prove the new jobs first on the same revision as the originals. Check red, canceled, missing and retried results as well as green. A skipped Actions job cannot stand in for a missing CircleCI result.

Coordinate the provider trigger and branch protection change with the owner. Require the new checks while the old ones still run. Verify bottom, upper, `NO-CI`, main and manual events before retiring obsolete requirements and jobs. If a provider fails to report correctly, keep the old jobs and restore the last verified requirements. Do not use a green placeholder.

## Refinement trigger and resume point

Extend the [first hosted comparison](01-run-every-test.md#hosted-verification) with elapsed time, queueing, credits and macOS minutes per PR on the proposed providers. Verify how the [stack base](https://docs.github.com/en/pull-requests/reference/stacked-pull-requests) and immediate base reach each provider. Verify real trigger and check names [under Q-13](README.md#questions-and-resolutions) before changing a trigger or requirement. The first comparison needs only the validation baseline and inventory.

[US-01, US-02 and R-01, R-03, R-06, R-12, R-15](README.md#requirements) apply. Respect [X-01–03](README.md#not-required-and-explicitly-avoided). The reset retains existing providers. No settings changed or migration started.
