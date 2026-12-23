# 07 · Put the remaining Mac validation on CircleCI

- Status: outline
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md)
- Shared context: [Overview](README.md)

## Intended outcome

A PR to main has one unambiguous set of required checks, no untrusted access to signing credentials and no GitHub Mac dependency. An upper stack PR gets basic checks without starting any simulator. For example, it may need a CircleCI Mac to lint Xcode string catalogs while the full iOS workflow remains off. Keep this migration separate from test selection so cost and coverage differences can be attributed to the move.

## Proposed placement

| Today | First destination to verify | Evidence before retiring the old job |
| --- | --- | --- |
| GitHub `Lint & Formatting` | Put portable guidance and lint on Linux where output matches. Run Xcode-sensitive checks on a small CircleCI Mac, including upper PRs. | Same failures on bad catalogs, symbols, attribution and guidance. Check actual upper PR event delivery. |
| GitHub `Repository tools`, which feeds the required `Tool Tests` status | Keep portable package tests, GIS, CircleCI Python tests and model checks on Linux when verified. Run SwiftSyntax, Ruby tests invoking Apple tools, simulator fixtures and other Mac-only checks on CircleCI. | Same discovered case IDs, outcomes and required environments. Start by moving the complete job if the split cannot be proved. |
| GitHub `Bumper Bowling` | CircleCI Mac using the pinned Swift toolchain | Rule, configuration and mutation failures reach the required status. |
| GitHub `Build & Test (macOS)` | CircleCI Mac with the host suites, optional Catalyst build and both unsigned preflights | Exercise current and proposed controllers against the exact PR source. Leave the signing context off. |
| Existing iOS and browser workers | Keep on CircleCI | Stable snapshot images, grouped results, browser projects and coverage verification. |

Keep GitHub Linux for the current web lint, provider orchestration, trusted release decisions and Pages. Keep the scheduled audience builds, unsigned capture and signed archives separate on CircleCI. Share ordinary download caches only where permitted. Never import a PR's tools or caches into a privileged job.

## How to change required checks

The [six current contexts](01-run-every-test.md#how-it-works) are real merge requirements. Record the owning app and exact names. Prove the new jobs first on the same revision as the originals. Check red, canceled, missing and retried results as well as green. A skipped Actions job cannot stand in for a missing CircleCI result.

Coordinate the provider trigger and branch protection change with the owner. Require the new checks while the old ones still run. Verify bottom, upper, `NO-CI`, main and manual events before retiring obsolete requirements and jobs. If a provider fails to report correctly, keep the old jobs and restore the last verified requirements. Do not use a green placeholder.

## Refinement trigger and resume point

Once the reset has hosted evidence, compare elapsed time, queueing, credits and macOS minutes per PR. Verify how the [stack base](https://docs.github.com/en/pull-requests/reference/stacked-pull-requests) and immediate base reach each provider. Verify real trigger and check names [under Q-13](README.md#questions-and-resolutions) before changing a trigger or requirement. This work can proceed independently of the other products after the first follow-up.

[US-01, US-02 and R-01, R-03, R-06](README.md#requirements) apply. Respect [X-01–03](README.md#not-required-and-explicitly-avoided). The reset retains existing providers. No settings changed or migration started.
