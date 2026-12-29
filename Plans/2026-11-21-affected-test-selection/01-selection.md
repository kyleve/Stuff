# 01 — How the local runner finds affected tests

Status: complete. [#555](https://github.com/kyleve/Stuff/pull/555) shipped the local selector. A later study found the [artwork omission](#the-installer-artwork-exception). This first step had no dependency. It covers [US-01 and R-01 through R-03](README.md#user-stories-and-requirements) within the [shared exclusions](README.md#exclusions).

## Summary

The local test runner could miss a snapshot suite when another bundle also compiled the changed file.

1. **Follow every matching source and resource to its test consumers.** Unknown paths trigger a full run, and an unreadable manifest stops selection.
2. **Use `./test --everything` for installer artwork changes this selector can miss.**

## How a shared source was missed

A test bundle can compile a file outside its usual directory. For example, [Project.swift](../../Project.swift) lists `TestStore.swift` as an extra source for `WhereUISnapshotTests`. Looking only at the first source entry found the ordinary `WhereUITests` owner and missed the screenshots. The fix had to preserve every match, including dependencies several targets away.

## How a change reaches the runner

[The root command](../../test) delegates selection to [Python](../../Tools/test_selection.py). For a normal local run, Git supplies the branch changes since the merge base with `origin/main`, plus staged, unstaged and untracked changes. Use `--base REF` to change the comparison. The old wrapper fell back to `HEAD` when it could not resolve the base, which could hide every committed change.

A rename matters in both directories. The selector reads it as a deletion and an addition, so consumers of the old file still count. Git separates paths with NUL bytes to preserve names containing newlines. Matching declared directories lets the selector recognize files that have already been deleted.

The selector reads SwiftPM's package description and the literal target declarations in `Project.swift`. Starting at all matching source and resource roots, it follows dependencies back to consumers, including test hosts and host-side package tests. Some dependencies come from build steps. For example, editing the Astro installer site can change HTML rendered by `ToolsSnapshotTests`. The selector lists those generator inputs explicitly.

## What happens when the answer is uncertain

| Situation | Decision |
| --- | --- |
| The graph is readable, but Git history is missing, a global build input changed or a relevant path has no known test consumer. | Run all iOS bundles and host macro tests. Show the reason. |
| The selector cannot interpret a required manifest declaration. | Stop. The bundle list itself could be incomplete. Use `./test --everything` while adding parser support. |
| Only ignorable documentation changed or the diff is empty. | Select no iOS bundles. Independent checks still apply by default. |

[The runner](../../Tools/test_runner.py) formats that decision for execution or for `./test --dry-run`. Add `--json` for exact paths, reasons, selected and skipped bundles, host tests and independent checks. Preview evaluates the package manifest but exits before checks, generation, builds or simulator work. The preview-only `--head REF` option makes [historical comparisons](02-local-experiment.md) possible.

A *logical bundle* groups the tests contributors request by module name. [Twelve library modules share a host](../2026-11-20-ios-test-performance/05-group-library-test-host.md) in full runs. The runner preserves those names when translating filters for grouped tests. If it falls back to running everything, the libraries still share their usual host.

## What review changed

Independent review reproduced four ways to get an incomplete answer. The [selection regressions](../../Tools/Tests/test_test_selection.py) cover the corrections.

| What could go wrong | Correction |
| --- | --- |
| Treating the entire installer directory as site input narrowed changes to app build scripts. | Name the site inputs and let unknown scripts trigger a full run. |
| A qualified `ProjectDescription.Target` return type hid the helper that adds host dependencies. | Recognize both return type spellings and reject an unreadable helper. |
| A computed product name began with a valid string literal. | Require the entire product expression to be literal. |
| A helper could supply dependencies or resources through nonempty defaults. | Reject defaults the parser cannot account for. |

## Execution record

The November 21, 2026 checks used base `ddb0a8546` and the implementation published as `d3955cb2652ddfaac117882db330357170bd15ad`. The [before and after probes](RESULTS.md#corrections-verified-against-main) compare identical inputs. Independent review found no further issues at the time.

| Check | Recorded result |
| --- | --- |
| Python contracts below | 58 passed once the grouped scanner could access the compiler cache outside the sandbox. |
| `mise exec -- npm run lint`, `./shellcheck`, `git diff --check` | All passed. |
| `./test CreditKitTests --no-generate` on iPhone 17 with iOS 27.2 | 11 passed. Build took 50.230 s and tests took 12.908 s. |
| Default checks | 30 architecture rule tests passed, with no violations. Flyover commands, attribution (1 run, 3 assertions) and backup upgrade (16 runs, 58 assertions) passed. |

```sh
python3 -m unittest Tools.Tests.test_test_selection Tools.Tests.test_test_runner \
  Tools.Tests.test_grouped_tests Tools.Tests.test_xcode_command_contracts
```

The first `./test CreditKitTests` generated the project, but the wrapper changed during execution. Only the rerun above counts. That explicit bundle run checked the simulator path. The public command regression separately compared previewed bundles with the filters passed to the build tools and checked invalid flags before launch.

The local run omitted the full app and snapshot suites. [STU-343](https://linear.app/kve/issue/STU-343) records the subsequent full PR validation on both providers. The [experiment](02-local-experiment.md) also shipped in the same merge, `327b3f58e`.

## The installer artwork exception

An icon already has an owner, so the unknown-file fallback cannot catch this case. The [installer registry](https://github.com/kyleve/Stuff/blob/3685c04e25080da1710eb037f546bf0eca4f661b/.github/installer-apps.json) names light and dark PNGs. The [site generator](../../Tools/InstallerKit/installer_site_data.py) reads them and the [offline fixture](https://github.com/kyleve/Stuff/blob/d3955cb2652ddfaac117882db330357170bd15ad/Tools/Tests/Fixtures/installer_update_site_snapshots.py) embeds those bytes in the pages WebKit captures.

After merge, changing either PNG alone selected `WhereTests` and skipped `ToolsSnapshotTests`. At `e7f6b738b` the local selector still lacks that connection. Include `ToolsSnapshotTests` explicitly for such edits, or run `./test --everything`. [STU-345](https://linear.app/kve/issue/STU-345) tracks both appearances, moved artwork and unreadable registrations. That follow-up is the remaining work against the broad ownership goal in R-01.
