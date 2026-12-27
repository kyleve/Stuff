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
| Default | `./test` | All TLA+ concerns followed by host, iOS unit and image tests |
| One model | `./tla-check -- LaunchLifecycle` | Validate one protocol without a simulator |
| One bundle | `./test WhereCoreTests` | You know exactly what you touched |
| Selected suites | `./test --only Bundle/Suite` | Focused behavior or coverage changes; repeat `--only` for each affected suite |
| Unit suite | `./test --all` | Shared behavior or integration risk spans the unit bundles |
| Image suite | `./test --snapshots` | Shared renderer or appearance changes affect image coverage across modules |
| Everything | `./test --everything` | All host checks, iOS unit and image bundles |

Use `--only Bundle/Suite/testName()` to focus on a single test. Plain `./test` works without a diff base. Explicit scopes, including `--everything`, leave models to `./tla-check`. The first model run downloads about 350 MB.
Reuse products with `--no-build` only when they include every change being validated.
Use `--no-generate` only while project-generation inputs remain unchanged.

## Architecture and host checks

Run `./lint architecture` for Bumper configuration, rule tests, source lint and direct Swift imports. `./lint` includes those and [the rest of checkout lint](../../../Tools/README.md#lint). Run lint separately from tests.

Named bundles and `--only` or `--only-file` requests run just those tests. The bundle name selects the scheme. `--snapshots` still builds required fixtures, including the installer site.
For a host-only run use `./test PeriscopeMacrosTests` or, where available, `./test MrReviewHostTests`.

Default, `--all` and `--everything` runs include all [host checks](../../../Tools/README.md#testing). Use `--skip-host-tests` only when another invocation owns those checks. Artifact consumers and CircleCI delegates follow their CI configuration.

After `./setup` run `Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests` for Python tool tests. Add `--group Agents` for one group or `--list` to inspect cases. Run `python3 -B -m Tools.InstallerKit.fastlane_tests` separately on Mac for Ruby. Tool changes also need the applicable [direct and public command checks](../../../Tools/README.md#testing). Use `./shellcheck` for shell changes.

## Snapshots

Run image checks for view/appearance changes, rendered stylesheet tokens or strings, SnapshotKit/SnapshotKitTesting, or reference images.
Use `--snapshots` for the full image suite or name individual snapshot bundles.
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
