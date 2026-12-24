# 02a · Give the shipping app and private test helpers a clear home

- Status: ready
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md)
- Shared context: [Overview](README.md) · [STU-407](https://linear.app/kve/issue/STU-407)

## Deliverable

Someone opening the Where product should be able to find the shipping app next to its modules. Today both the product directory and the app inside it are named `Where`. The app becomes `App/`. Its Xcode target remains `Where` and still hosts `WhereTests`.

The same ownership question applies to the tools. A contributor changing a model fixture currently finds it in the shared test directory even though only two TLA test files import it. Move each private helper to the group that uses it. Leave test names and discovery intact.

Why stop here? In the [layout trial](README.md#research-and-evidence) both options kept all 115 production Python import pairs. Moving tool implementations under `Sources/` also introduced nine launchers and changed six installer imports that would need attention again in [03](03-installer-handoff.md).

## Steps

1. **Move the host and its consumers together.** Move the inner directory to `Apple/Apps/Where/App`. Keep the existing sources, scripts, resources and tests together. Update [Tuist](../../Apps/Project.swift), [Bumper](../../BumperBowling.swift) and its rule fixtures, [installer artwork](../../.github/installer-apps.json), attribution, icon and symbol commands, and live documentation. A successful app build alone could miss an installer that still asks for an icon at the old path. The [PR report](../../Tools/Reports/pr_change_counts.py) also derives names from paths. Keep the product name in the report so two hosts do not collapse into a single “App” row.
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

## Progress and execution record

Captured the baseline at `6abeb1217`. Tool discovery listed 746 cases. The shard check found 85 suites. The installer fixture matched [the earlier measurement](experiments.md#can-the-installer-site-consume-an-artifact).

## Resume point

[Plan review](README.md#phase-02a) is complete. Begin with the host and its consumers above #819.
