# 01 · Run the full suite

- Status: executing
- Depends on: None
- [Shared decisions](README.md#shared-decisions)

Editing a README halfway up a PR stack should run the same tests as changing a shared library at the bottom. A push to main gets a fresh run even if the merged PR just passed. This is the reference run for evaluating future changes. Leave the PR unmerged until the owner is ready to restore selection.

Plain `./test` checks every model and runs the full native suite, including host and architecture checks. Explicit scopes stay available. Pushes to feature branches have no separate validation run. Their PRs still get one.

## Who runs what?

| Trigger | GitHub Actions | CircleCI |
| --- | --- | --- |
| PR, including stacked, draft or titled NO-CI | Guidance, lint and rule tests, every TLA+ concern, tool groups, GIS, architecture and host tests, unsigned preflights | All websites, both browsers where configured, iOS units and every snapshot shard |
| Push to main | Same full validation. Request an archive for each enabled app present on every push, even a README edit. | Same full validation. Signing requires a separate trusted request. |
| Manual validation | Dispatch CI on a revision | Trigger `manual_full_gate=true` on the same revision |
| Scheduled or publishing work | Keep the Flyover and installer controllers separate | Daily Where audience builds, trusted archive or Flyover export only |

Remove the nightly safety net for selective CI. Remove the repository's cancellation of earlier main pushes. Keep the five protected Actions names. **Web Checks & Tests** will run real web lint and rule tests on Linux. **Lint & Formatting**, **Tool Tests**, **Bumper Bowling** and **Build & Test (macOS)** retain their Mac checks. Run models on Linux and require positive success in a protected job, so a failed or timed-out model job fails validation. Put the web Mac in the already protected **iOS CI** workflow. A failed browser run then blocks the CircleCI check directly. Use distinct manual check names on both providers. A green manual run on the head must never replace a failing PR merge check.

## What does an upper PR test?

The proposed merge can contain a reader absent on the head. Use GitHub's PR merge checkout. On CircleCI pin the PR's merge ref once before web and native work. Verify that the second parent is the event head. An ordinary first parent is the event base. In a stack the first parent can itself be the lower PR's prospective merge, whose second parent must be the immediate base. In [this pair of merges](https://github.com/kyleve/Stuff/commit/2c1a352118331b5f348960da81c260cb18f89bb2), the lower merge is [82bf2d159](https://github.com/kyleve/Stuff/commit/82bf2d159daa8251d98f4d457b72734944aea747). The upper merge combines that lower merge with the upper head `548b8ea4c`. The lower merge combines main `ff789d182` with `4ff309baf`, the immediate base of the upper PR. Checking the head alone would omit any new test added on the target branch.

Retry a lagging merge ref briefly. Reject stale heads, unrelated parents and missing refs. Pin the resolved merge for every job in that CircleCI workflow. An update on main can regenerate a lower merge without changing the two branch tips. These checks authenticate each provider's checkout independently and cannot prove two providers observed the same instant. Use the exact event revision for pushes and manual runs.

Unsigned installer preflights check the actual PR source against both the deployed and proposed controller. This differs deliberately from validation of the merged tree. A labeled installable build uses the head. No PR validation job receives the signing context.

## Steps

1. Remove the archive dependency filter and release-history lookup from [distribution](../../Tools/InstallerKit/installer_distribution.py). The trusted planner can now run on Linux. Retain app registration, source presence, labels, exact source, concurrent retirement and supersession checks.
2. Remove skip diagnostics and comparisons from [weekly costs](../../Tools/Reports/ci_cost.py). Retain charges, retries, elapsed time, history and the public command. Include the old workflow names for mixed weeks.
3. Replace [Actions](../../.github/workflows/ci.yml) and [CircleCI](../../.circleci/config.yml) selection with fixed commands. Build both aggregate schemes once. Install locked web dependencies and render fresh production HTML through [the test project](../../Tests/Project.swift). Run unit tests without filters, always compare the Xcode snapshot inventory and use the existing four-way partition including intake. Verify the build, logical unit bundles and every shard's actual cases on the same workflow. Reject missing, stale, duplicate, failed or skipped-only coverage. An empty intake reports zero without invoking an empty filter.
4. In [the test command](../../test), run `./tla-check` followed by the full native scope when no scope was supplied. Retain explicit suites, host commands, architecture, artifact and rerun behavior. Remove diff, preview and audit options. Move the pieces of manifest reading still needed by direct imports, grouped tests, snapshots and pinned TLA+ review to their consumers. Delete inference, reuse, comparison-only commands, obsolete tests and old guidance. Change the producers and consumers of a private protocol in one working commit.

## Acceptance and verification

Run from the checkout root on the pinned Mac. Use [tool contracts](../../Tools/AGENTS.md), [test guidance](../../.agents/skills/running-tests/SKILL.md) and [the GitHub workflow](../../.agents/skills/github-workflow/SKILL.md).

| Requirement | Check | Expected evidence |
| --- | --- | --- |
| R-01, R-02 | `python3 -m Tools.Testing.tool_tests`, `python3 -m unittest discover -s .circleci/Tests`, `./snapshot-shards check` | Real command fixtures, ordinary and stacked PRs, main, manual and trusted events. Unrelated and moving parents, missing model success, green manual runs on the same head, partial results and stale builds cannot substitute for a passing PR. Preserve every case unrelated to deleted policy. |
| R-01 | `./test --help`, `./ide --no-open`, `./test --record never --review` plus fake process checks for named scopes and model failure | All models, architecture, host, unit and image checks. No reference updates. Explicit scopes stay focused. |
| R-01 | `mise exec -- npm ci`, `python3 -m Tools.CI.web_worker` and the GIS tests below | All workspace checks, unit suites and browser projects run. A real changed stylesheet appears in fresh HTML. |
| R-01, R-02, X-02 | `mise exec -- npm run lint`, `mise exec -- npm run test:lint`, `./shellcheck`, `./swiftformat --lint`, `./xcstrings --lint`, `./sf-symbols --lint`, `./attribution --check`, `./sync-agents`, `./sync-agents --check`, `git diff --check` | No drift. Inspect all six hosted checks and compare names and providers with protection. Simulate release calls only. |

Use `mise exec python@3.12 -- python -m venv .build/gis`, install `Apple/Apps/Where/RegionKit/Tools/requirements-boundaries.txt` with that environment's pip using `--only-binary=:all:`, then run `.build/gis/bin/python -B -m unittest discover -s Apple/Apps/Where/RegionKit/Tools -p 'test_*.py'`. Compare output of `python3 -m Tools.Tests.Fixtures.installer_update_site_snapshots --output FILE` before and after a temporary stylesheet edit in a disposable copy. Also check the generated target's build phase always invokes that renderer and contains no path to the old fixture cache. A successful standalone render alone cannot catch stale bundled data.

## Recovery and exclusions

Rerun the entire workflow for a missing or mixed workspace. A superseded PR needs a new run on the current head. Never combine a prior build and a fresh result. Check failures before retrying. Revert the coupled workflow and command change together if necessary. The handoff checks compare immutable identities. No application protocol or model changes are needed. See [X-01–03](README.md#not-required-and-explicitly-avoided).

## Decisions and revisions

December 23 owner answers [Q-01–03, Q-06–07](README.md#questions-and-resolutions) define [US-01 and US-02](README.md#user-stories), [R-01 and R-02](README.md#requirements). Keeping the former selectors behind an always-full flag would retain every migration constraint.

## Progress and execution record

Discovery on `04ee60039` listed 1,191 tool cases before removal. Removed the automatic archive filter. The InstallerKit group passed 189 Python and 26 Ruby cases. The narrower archive and workflow checks passed 31 cases. Ran the planner against fixtures only. No distribution was triggered.

Removed the weekly audit’s dependency on selection records, including matched manual controls. All 38 Reports cases passed. GitHub attempt timing and separate CircleCI setup and web charges still appear for earlier weeks. The local mise Python shim has no default outside the checkout. Put the system Python on PATH for the temporary-directory entry point tests.

## Resume point

Replace the coupled workflows and local commands. Start by moving model and target inventories to their owners.
