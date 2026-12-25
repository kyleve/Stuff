---
name: running-tests
description: Select and run repository checks with ./test, or diagnose simulator and snapshot failures.
---

# Running tests

Use `./test` for iOS bundles. Its `--help` owns the flag list.
When deciding what a test should prove or which dependencies it needs, use [test design](../../../.agents/references/test-design.md).

## Documentation-only changes

Pure documentation or comment-only changes can skip `./test`.
When changed files are in the formatter's scope, run `./swiftformat --lint`. Otherwise, skip it.
Record skipped checks and the reason in the commit or PR validation.

Configuration, scripts, generator inputs, executable examples, and app-rendered copy need checks for their actual effect.

## Pick a tier

Pick the **narrowest tier that covers the change**:

| Tier | Command | When |
|------|---------|------|
| Affected | `./test` | Default — affected bundles and TLA+ models, including local edits against `origin/main` |
| One bundle | `./test WhereCoreTests` | You know exactly what you touched |
| Selected suites | `./test --only Bundle/Suite` | Focused behavior or coverage changes; repeat `--only` for each affected suite |
| Unit suite | `./test --all` | Shared behavior or integration risk spans the unit bundles |
| Image suite | `./test --snapshots` | Shared renderer or appearance changes affect image coverage across modules |
| Everything | `./test --everything` | All iOS unit and image bundles plus default host/architecture checks |

Use `--base REF` for another diff base and `--only Bundle/Suite/testName()` for a focused selection.
Preview with `./test --dry-run` before running a mixed change. Plain `./test` runs affected models automatically. Model-only changes need no simulator. The first model run downloads about 350 MB. Explicit test scopes leave models to `./tla-check`.
Reuse products with `--no-build` only when the same scheme was built with every change being validated. Mr Review-only runs use focused schemes.
Use `--no-generate` only while project-generation inputs remain unchanged.

## Architecture and host checks

Native runs include Bumper Bowling. `--architecture-only` selects it alone.
`--skip-architecture` is for CI jobs whose dedicated Bumper job owns that check.

For a [Mr Review-only change](../../../Tools/README.md#mr-review-changes), preview with `./test --dry-run`. Affected runs select the standalone Mac suite and the app bundles that consume the change. Named Mr Review bundles can run independently. Use `./test MrReviewHostTests` for the Mac suite alone. Install locked npm dependencies first. These runs keep architecture enforcement and skip unrelated host and rule tests.

Other unit-capable scopes include the backup-upgrader regression. `--all` and `--everything` also include `PeriscopeMacrosTests` and `MrReviewHostTests`.
Use `--skip-host-tests` only when another invocation owns those checks. Artifact consumers and CircleCI delegates follow their CI configuration.

Run `python3 -m Tools.Testing.tool_tests` for both tool languages, or add `--group Reports` for a group. Tool changes also need the applicable [direct/public-command checks](../../../Tools/README.md#testing); shell changes use `./shellcheck`.

## Snapshots

Run image checks for view/appearance changes, rendered stylesheet tokens or strings, SnapshotKit/SnapshotKitTesting, or reference images.
The affected scope already selects image bundles through the dependency graph.
Read [snapshot validation](references/snapshots.md) when selecting, reviewing, or recording image coverage.

## When tests fail

Read Swift Testing's `↳` details, not only its “Issue recorded” headline.
For capture failures, use [snapshot validation](references/snapshots.md).
For launch failures or CI-only failures, use [failure diagnosis](references/failures.md).

## Simulator

`./test` owns destination selection through `./simulator`.
Use a UDID, never a device name, for necessary one-off `simctl` operations.
Read [failure diagnosis](references/failures.md#simulator-launch) only for simulator recovery.

## Environment

iOS bundles require macOS and Xcode. Use [Environments and CI](../../../.agents/references/environments.md#what-works-on-linux) for Linux checks.
Report the tested revision, suites, and actual test/image counts; builds and empty selections are not behavior coverage.
