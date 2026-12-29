# 02a · Give the shipping app and private test helpers a clear home

- Status: complete
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md)
- Shared context: [Overview](README.md) · [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

Two directories named `Where` and a shared folder full of private test helpers made it hard to tell which code belonged together.

1. **Find the shipping app in `Apple/Apps/Where/App/`.** The Xcode target is still `Where` and still hosts `WhereTests`.
2. **Find private test helpers beside their callers.** The move preserves test names and discovery across Python and Ruby.

## Why stop here?

Only two TLA test files used the model fixture in the shared test directory. Moving the fixture made its owner clear. In the [layout trial](README.md#research-and-evidence) both options kept all 115 production Python import pairs. Moving tool implementations under `Sources/` also introduced nine launchers and changed six installer imports that would need attention again in [03](03-installer-handoff.md).

## Steps

1. **Move the host and its consumers together.** Move the inner directory to `Apple/Apps/Where/App`. Keep the existing sources, scripts, resources and tests together. Update [Tuist](../../Apps/Project.swift), [Bumper](../../BumperBowling.swift) and its rule fixtures, [installer artwork](https://github.com/kyleve/Stuff/blob/3685c04e25080da1710eb037f546bf0eca4f661b/.github/installer-apps.json), attribution, icon and symbol commands, and live documentation. A successful app build alone could miss an installer that still asks for an icon at the old path. The [PR report](../../Tools/Reports/pr_change_counts.py) also derives names from paths. Keep the product name in the report so two hosts do not collapse into a single “App” row.
2. **Put private helpers with their tests.** Move each helper into `Tools/<group>/Tests/Support/`. For example, `Tools/Tests/model_fixture.py` becomes `Tools/TLA/Tests/Support/model_fixture.py`. Apply the same rule to the Ruby guidance helper in Agents and both artifact builders in Flyover. Update all imports and relative loads. Keep the existing shared examples in [Tools/Tests/Fixtures](../../Tools/Tests/Fixtures). Document the convention in [Tools](../../Tools/README.md#testing).

## Acceptance and verification

[R-08](README.md#requirements) serves [US-01 through US-03](README.md#user-stories). Compare each step with the parent `6abeb1217` from the repository root on macOS with the pinned tools. Save the baseline before moving files. Keep generated output outside Git.

| What must stay true | How to check |
| --- | --- |
| The same targets build the same sources. | Run `./ide --no-open`, then `mise exec -- tuist graph --format json --no-open --output-path "$out"` with a different output directory for each revision. Compare project, target, product, bundle ID, source membership and dependency pairs after accounting for the host rename. Use [the native inventory method](inventory.md#how-far-does-a-native-edit-travel). |
| The app still packages its resources and the installer still renders all pages. | Run `./attribution --check`, `./icons --list`, `./icons --refresh-previews --dry-run`, `./sf-symbols --lint` and `./test WhereTests ToolsSnapshotTests --record never --review`. Compare the 12 pages from `python3 -B -m Tools.Tests.Fixtures.installer_update_site_snapshots --output "$out/site.json"` byte for byte. Inspect any screenshot differences separately. |
| No existing test disappears or changes group. | Compare `python3 -B -m Tools.Testing.tool_tests --list` and `./tla-check --list` before and after. Run `python3 -B -m Tools.Testing.tool_tests` and `./snapshot-shards check`. Check test identities as well as totals. Exercise old and new host names, a second product and a sibling module as subtests in the existing Reports case. |
| Old paths cannot quietly bypass checks. | Inspect Bumper's scopes and mutation cases, run `./test --architecture-only`, and search active callers for the previous paths. Run `./sync-agents`, `./sync-agents --check`, `./swiftformat --lint`, `./shellcheck`, `mise exec -- npm run lint` and `git diff --check`. |

## Recovery

Keep the host move and helper move in separate commits. If a check finds a stale caller, repair it with its owning move and repeat the failed comparison. If a move must be backed out, revert its complete commit, regenerate the workspace and repeat the relevant checks. Preserve the original artwork and reference images.

## Decisions and revisions

December 23. The owner chose the [focused trial](README.md#research-and-evidence) in [Q-15](README.md#questions-and-resolutions). This is groundwork above the run-all base. Keep [X-01 through X-03](README.md#not-required-and-explicitly-avoided) in force. Leave CI, release authority, web workspaces and production tool imports intact. Package work begins in [03](03-installer-handoff.md) and the independent generator extraction belongs to [06](06-region-release.md). No protocol or model changes.

### Reassessment

Keep the focused layout. In an in-memory trial with a second app, the [project parser](../../Tools/Testing/test_targets.py) found the new host, [CircleCI’s coverage check](../../.circleci/verify_coverage.py) found its test bundle, and the PR report kept the two product names distinct. A new host still needs intentional registration in [the aggregate suites](../../Tuist/ProjectDescriptionHelpers/TestSuites.swift) and [workspace](../../Workspace.swift). Signing remains a separate decision.

A group can share a helper by ordinary import or relative load. It needs no new runner. The directory change does nothing to separate the installer producer from its consumers. [03](03-installer-handoff.md) still needs its own installed-package check and a fixture that the site can read independently.

## Progress and execution record

Captured the baseline at `6abeb1217`. Tool discovery listed 746 cases. The shard check found 85 suites. The installer fixture matched [the earlier measurement](experiments.md#can-the-installer-site-consume-an-artifact).

### Host and callers

The no-Git report test and Flyover's clean checkout could both pick up a Python shim when constructing their own search paths. The first also failed on #819. [Test setup](https://github.com/kyleve/Stuff/commit/a841cbf71a124adf5b7311b4f3322cad929ec6cb) now uses the running interpreter. The report test and the Flyover command suite passed with the shim still on the outer path. Five new report subcases failed before the host label fix and passed afterward.

- The graph comparison found the same 62 repository targets, 240 internal links, 1,944 source memberships and 32 schemes. Tuist can reorder device destinations and build configurations. Compared destinations as sets and matched each configuration to its settings by name. Resources, scripts, bundle IDs and tested host settings matched. Tuist reported no implicit dependencies. All 36 Bumper tests and the architecture scan passed.
- `./test WhereTests ToolsSnapshotTests --record never --review` passed 53 app tests and one installer snapshot test on iPhone 17, iOS 27.2. Seven captures differed from their references by at most three channel levels within tolerance. No references changed. All 12 pages in the built fixture matched #819 byte for byte. The built app contained both extensions and the original attribution report. Unsigned preflight passed with both main's controller at `04ee60039` and the proposed controller.
- The icon dry run covered three icons. Attribution verified 36 credits. The symbol check, 55 Architecture, Icons and Reports tests, guidance and lint passed. Of 32 moved files, only the attribution output path changed.

### Private test helpers

After [the host move](https://github.com/kyleve/Stuff/commit/73787a56d360b9618364ef7f338d1f9df92e2bf5), moved four helpers and changed 19 imports or relative loads in 18 files. Discovery was byte-identical to the parent across 91 test files in 15 groups and all 13 models. The existing shard plan still covers 85 suites.

- `python3 -B -m Tools.Testing.tool_tests` passed 589 Python and 157 Ruby cases. `python3 -B -m Tools.Testing.run_unittests .circleci/Tests` passed 27 cases. `mise exec -- npm run test:unit --workspaces` passed 141 cases across the three sites.
- Repeated the graph and installer input comparisons. The 12 pages still matched. The new icon paths produce the same published URLs and bytes. Adding `--timings` to the native run confirmed 24 distinct captures. The same seven had the same within-tolerance differences as in the host step. All 53 app tests passed again.
- The guidance, formatting, shell, symbol, attribution and lint checks passed, including all eight cases in `mise exec -- npm run test:lint`. `./xcstrings --lint` verified 11 catalogs. No test references changed.
- Independent correctness, architecture and simplicity reviews covered the parent through both moves. Clarified which TLA tests share the builder and when new fixtures belong in the shared directory. [Reassessment](#reassessment) records the decision and remaining work.

### Hosted verification

[PR #820](https://github.com/kyleve/Stuff/pull/820) delivers revision `068ba988-f427-4ee0-bed4-0502a0a0b41d` above [#819](https://github.com/kyleve/Stuff/pull/819). At [`214c1fb61`](https://github.com/kyleve/Stuff/tree/214c1fb613802c67cdd76bbc47540eff93fe2b23), [CI](https://github.com/kyleve/Stuff/actions/runs/51479700048) passed Lint & Formatting and Web Checks & Tests. It skipped the five full-validation jobs and the lint rule tests inside the web job. [Distribution planning](https://github.com/kyleve/Stuff/actions/runs/51479698549) passed and skipped both publication jobs. GitHub reported no CircleCI validation on this upper PR. This is one observation for [Q-13](README.md#questions-and-resolutions). It does not establish every provider trigger.

## Resume point

Both moves are complete. For [03](03-installer-handoff.md#refinement-trigger-and-resume-point), start with [Q-10](README.md#questions-and-resolutions). Trace the deployed and historical commands that need to keep working when InstallerKit becomes a package.
