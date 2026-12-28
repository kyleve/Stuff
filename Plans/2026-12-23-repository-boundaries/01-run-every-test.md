# 01 · Run every test

- Status: complete
- Depends on: None
- Shared context: [Overview](README.md)

## Summary

The old selector could skip a failing test when it missed a dependency.

1. **Run the full suite on every bottom PR and main push.** Upper PRs keep guidance and lint. A PR title containing `NO-CI` opts out.
2. **Run all models and native tests with plain `./test`.** Explicit scopes still let developers run one bundle or suite.
3. **Request an archive for every eligible app on main.** Signing and publication still have their own checks.

## What does full validation cost?

[Four historical runs](../../CI_COST.md#what-a-full-run-costs) cost $5.10–$5.42 each for native validation alone. This excludes websites, GitHub jobs, additional audience builds and signed archives. Expect higher spend while the base is active.

## How it works

The reset removes the Linux selection step, Mac preview, separate web assignments and prior-run lookup. The build and workers still have to show which tests actually ran.

| Event | GitHub Actions | CircleCI |
| --- | --- | --- |
| PR directly to main, push to main | Full lint, models, tools, web lint and lint guards, architecture and host checks | All site tests and every iOS bundle |
| Upper PR in a stack | Guidance and lint | No test pipeline |
| PR with `NO-CI` in its title | No validation | No validation |
| Explicit full run | Dispatch CI on the desired revision | Trigger `manual_full_gate=true` on that revision |
| Trusted schedules and publishing APIs | Keep publication separate | Keep audience compiles, Flyover export and signed archives separate |

Use GitHub's prospective merge for PR validation. Fetch the matching merge ref on CircleCI and check both parents before running PR code. A moving ref should fail visibly. Let a new PR head cancel superseded PR work. Give main pushes and manual dispatches distinct concurrency groups so each gets a run. Keep all lint on upper PRs, including the Python and web checks. Skip lint regression tests there.

The six protected contexts are **Lint & Formatting**, **Web Checks & Tests**, **Tool Tests**, **Build & Test (macOS)**, **Bumper Bowling** and **iOS CI - 5f599fdc**. Run all models on Linux. **Tool Tests** must fail if either the model or tools job fails, times out or reports no result. For the two unsigned installer preflights use the actual PR source with both deployed and proposed controllers. Signing remains exclusive to trusted main.

For example, a README edit in a PR still builds and tests the proposed merge. The two preflights check the separate PR head because that is the source an installable build would use. They exercise non-secret settings without a signing context. An ordinary unlabelled PR gets no signed build. After a push to main the planner requests a fresh archive for every enabled app present at that revision, even for this README edit. Superseded revisions still stop before publication.

An unqualified `./test` runs `./tla-check` and the existing full native scope, including architecture and host checks. Explicit `--all`, `--everything`, `--snapshots`, named bundles, `--only` and `--architecture-only` keep their existing meanings. CI builds and artifact readers leave model execution to the dedicated job. Retired diff, explanation and audit flags must fail before setup.

## Steps

1. Remove the main archive filter from [the trusted planner](../../Tools/InstallerKit/installer_distribution.py) and its SwiftPM dependency. Keep enabled-app, exact-source, eligibility, retirement and freshness checks. Run planning on Linux. Retain the controller’s public command for queued workflows.
2. Separate [the weekly cost collector](../../Tools/Reports/ci_cost.py) from selection evidence. Keep actual workflow cost, retries, PR costs and GitHub duration. Stop computing avoidance, matched controls and fallback causes. Preserve published historical tables.
3. Replace [Actions](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml) and [CircleCI setup](../../.circleci/config.yml) with a fixed event policy. Keep all six protected check names. Use the Linux web check for npm lint and its regression tests. Put all workspace checks, units, browser projects and the Flyover command in the required CircleCI workflow. Remove the nightly selector backstop. Keep deployment schedules separate. Use a single static CircleCI config. On the daily audience schedule always compile both schemes, including on an unchanged main. This trades idle-day compute for deleting the setup and history lookup. The scheduled builds have no signing context.
4. Always build both aggregate iOS schemes once. Run `mise exec -- npm ci` on the builder. Remove the prebuilt switch from [the test project](../../Tests/Project.swift) and its cache helper. Generate the installer HTML through the same production script used locally. Preserve grouped bundle identities, validate the build manifest before simulator execution, compare Xcode's snapshot enumeration to the inventory, and cover every shard including empty intake. Use the existing four workers. A new suite that is absent from the three measured shards goes to the fourth worker. Require actual JUnit results. A failed, missing, duplicated or stale worker cannot satisfy the workflow.
5. At [the test command](../../test), replace implicit Git inspection with the full default. Extract only the manifest parsing needed by architecture and test execution. Preserve model directory, manifest and pinned review validation in [Tools/TLA](../../Tools/TLA). Delete the old selector, comparison tools, proof formats and their exclusive tests. Update current guidance. Historical plan records stay where they were.

Steps 3–5 change both ends of the same execution interface. Keep the cutover atomic if splitting would leave a broken caller or require an interim adapter.

## Acceptance and verification

Work from the repository root using [the tool contract](../../Tools/AGENTS.md) and [test guidance](../../.agents/skills/running-tests/SKILL.md).

| Scope | Check | Expected result |
| --- | --- | --- |
| R-01, R-03 | Exercise workflow triggers with PR, upper, opt-out, push, manual and publication inputs. Compare the six check names with branch protection. Simulate consecutive pushes, an upper PR and failed or unavailable model results. Run `python3 -m Tools.Testing.tool_tests` and `python3 -B -m Tools.Testing.run_unittests .circleci/Tests`. | No diff-based work. Empty workers are permitted only for a verified empty shard. Simulated signing and failure paths remain covered. |
| R-01 | Run `./snapshot-shards check`, `mise exec -- npm run check`, `mise exec -- npm run test:unit --workspaces`, the browser worker and RegionKit tests in the pinned GIS environment. | Every registered workspace, browser project and shard is accounted for. |
| R-02 | Run the default via command tests with fake processes, `./test --help`, and a real `./test --record never`. Check explicit and invalid scopes as well as model failure. | Default runs the entire model inventory and both iOS schemes. Explicit filters reach the requested scope. No reference changes. |
| R-01–03 | Run `mise exec -- npm run lint`, `mise exec -- npm run test:lint`, `./shellcheck`, `./swiftformat --lint`, `./sync-agents`, `./sync-agents --check`, `./attribution --check` and `git diff --check`. Inspect hosted PR checks. | Current guidance and all active contracts agree. Record hosted limits separately. |

For the site check, install Git LFS and mise as in [the environment guide](../../.agents/references/environments.md). From a hydrated checkout on macOS, run `python3 -m Tools.CI.web_worker`. The worker installs the locked npm dependencies, Chromium and WebKit and checks all browser projects. In a disposable checkout, change only a color used on the installer home page. Run `python3 -m Tools.Tests.Fixtures.installer_update_site_snapshots --output FILE` before and after. Confirm the new CSS reaches the inline HTML and no snapshot reference changes.

For the GIS checks, use a temporary directory as the virtual environment and run from the root.

```sh
venv="$(mktemp -d)"
mise exec python@3.12 -- python -m venv "$venv"
"$venv/bin/python" -m pip install --only-binary=:all: -r Apple/Apps/Where/RegionKit/Tools/requirements-boundaries.txt
mise exec -- "$venv/bin/python" -B -m Tools.Testing.run_unittests Apple/Apps/Where/RegionKit/Tools
```

## Recovery

Correct a broken worker on the base branch and rerun the affected checks on one revision. If the cutover must be backed out, revert its consumers and producers together. Keep the last known published catalog untouched. A stale event needs a fresh run. Do not relax identity checks or deploy to validate a change.

## User stories and requirements

[US-01 and US-02](README.md#user-stories) require [R-01 through R-03](README.md#requirements). [X-01 through X-03](README.md#not-required-and-explicitly-avoided) apply.

## Decisions and revisions

The December 23 answers to [Q-01 through Q-03 and Q-06](README.md#questions-and-resolutions) define the event, local and archive scopes. The audience builds compile other configurations and are independent of test avoidance. No modeled app protocol changes.

## Progress and execution record

December 23. Removed the main archive filter and the planner’s Mac dependency. A two-app command test first failed on the previous release lookup. The new behavior passed the 188 Python and 26 Ruby InstallerKit cases and the distribution workflow check. No signing or live publication.

December 23. Removed selection diagnostics and controls. All 37 offline report tests passed using system Python with the unconfigured mise shim removed from PATH. A read-only five-week preview reproduced the published PR economics, workflow costs and GitHub runtime through December 20, including $495.64 across 177 PR checks in the last week.

### Local cutover verification, December 23

- **Sites.** All 141 workspace cases and two loader cases passed. Playwright reported 199 passes and five skips in Flyover and 160 passes in Mosaic. The production fixture script reflected a one-line color change on all 12 pages.
- **Native command.** Both schemes finished on the first run. Editing the script during that run interrupted its summary. A second unchanged `./test --record never --review` passed on iPhone 17 with iOS 27.2, including 108 model configurations, 36 architecture tests, 28 macro tests, Flyover command checks, two attribution and 37 backup cases.
- **Results.** Replayed both runs through the converter and verifier. Each had 3,313 passing units, two operator skips and 93 passing snapshots. Splitting the results locally covered 24 unit bundles and 85 snapshot suites including an empty fourth shard.
- **Image review.** No reference files changed. The second run recorded 325 image differences within the existing tolerances and eight intentional missing-reference probes. The seven installer comparisons with differences matched the first run's pixel counts. [The WebKit input in the built bundle](experiments.md#can-the-installer-site-consume-an-artifact) matched the staged prototype.
- **Tools and CI.** Passed 589 Python and 157 Ruby tool tests, 17 GIS tests, 27 CircleCI helper tests, the shard check, lint including eight regression cases, guidance, attribution, CircleCI config validation and diff checks.
- **Review.** The fixes in `200e02f32` cover empty suites, mixed worker attempts and browser discovery. Breaking a fourth workspace's browser script, omitting a required test group or mixing snapshot job attempts now fails validation.

## Hosted verification

[PR #819](https://github.com/kyleve/Stuff/pull/819) delivered [the reviewed revision](README.md#review-and-delivery) on December 23. All six protected checks passed on `95005b342` against `04ee60039`. GitHub's proposed merge was `cceb1015b`.

- [Actions](https://github.com/kyleve/Stuff/actions/runs/51446377903) finished in 11m 21s. The logs confirmed the local tool, GIS, model, helper, architecture and host totals. Both unsigned controller checks passed. The required tools result followed both the models and repository tools jobs.
- [CircleCI](https://app.circleci.com/workflow/6bd5f224-5ff0-4362-96fb-bef596f932ed) finished in 15m 47s. The recorded class, case name and outcome matched all 3,315 local unit and 93 snapshot records. All nine browser projects also matched by project, spec and result. The three nonempty assignments covered 37, 21 and 27 snapshot suites in 39, 25 and 29 cases. The [verifier](https://app.circleci.com/workflow/6bd5f224-5ff0-4362-96fb-bef596f932ed/job/d0efd0ac-0d52-4640-ac56-86c4e6b7f733) required the fourth worker's empty result.
- CircleCI Insights reported 10,235 compute credits for **web and native combined**. That is about $6.14 at [the report's historical rate](../../CI_COST.md#machines-and-rates). It excludes storage, GitHub and distribution. The four earlier figures above cover native validation only. This is one observation, insufficient to estimate savings.

The [trusted planner](https://github.com/kyleve/Stuff/actions/runs/51446378118) ran from main on this unlabelled PR and correctly skipped distribution and retirement. The changed main planner was tested offline. Upper stacks, opt-out, main, schedules and manual triggers were checked in command and workflow tests or by inspection. We did not push to main, exercise signing, change required checks or deploy.

## Resume point

Keep full validation during follow-up work. Use [07](07-circleci-macos.md) for the proposed provider move and [08](08-affected-checks.md) for any future change to coverage.
