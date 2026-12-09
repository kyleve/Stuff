# What the local selector would run for six merged PRs

Four changes could skip 15–23 of 28 iOS bundles. Two kept every bundle. The difference is easiest to see in the screen and layout changes. The screen change touched 149 paths but reached only one snapshot bundle. The layout change touched 30 paths and changed shared SnapshotKit code used by all six.

## Results

Each row counts logical test bundles by their original module names, even when several run in the same host. The last column combines both kinds of bundle.

| Landed change | Paths | Ordinary selected of 22 | Snapshot selected of 6 | Skipped of 28 |
| --- | ---: | ---: | ---: | ---: |
| [#506 — Shared screen roots](https://github.com/kyleve/Stuff/pull/506) | 149 | 4 | 1 | **23** |
| [#496 — Device Layout Lab](https://github.com/kyleve/Stuff/pull/496) | 30 | 7 | 6 | **15** |
| [#494 — Flyover pan and zoom](https://github.com/kyleve/Stuff/pull/494) | 9 | 4 | 2 | **22** |
| [#537 — Remote-history counter](https://github.com/kyleve/Stuff/pull/537) | 2 | 4 | 1 | **23** |
| [#495 — Data compatibility](https://github.com/kyleve/Stuff/pull/495) | 200 | 22 | 6 | **0** |
| [#503 — Astro prototype command](https://github.com/kyleve/Stuff/pull/503) | 11 | 22 | 6 | **0** |

All four narrower runs included `WhereIntentsTests`, `WhereTests`, `WhereUITests` and `WhereUISnapshotTests`. The remaining choices show how far each change reached.

- **Shared screen roots** added `SnapshotKitTestingTests`.
- **Device Layout Lab** added `FlyoverTests`, `InstallerKitUITests`, `SnapshotKitTestingTests`, `SnapshotKitTests` and the other five snapshot bundles.
- **Flyover pan and zoom** added `FlyoverTests` and `FlyoverSnapshotTests`.
- **Remote-history counter** added `WhereCoreTests`.

For data compatibility, the first path without a known consumer was `.bumper/Sources/WhereProjectRules.swift`. The diff also included specification inputs. For the prototype command, `Tools/Tests/test_prototype.py` was enough to trigger a full run. One uncertain path can affect more tests than all the known paths combined.

Both full runs would use the grouped full scheme and add `PeriscopeMacrosTests` on the host. The four narrower selections omitted the macro tests. Architecture, Flyover command, attribution and backup-upgrader checks stayed enabled in every preview.

## Method

On November 21, 2026 we chose [six examples by area](02-local-experiment.md#why-these-six-prs) from the 55 latest merged PRs. We compared each landed commit with its first parent. Nothing was filtered out of the diff.

To reproduce the table, use a clean checkout of [the merged change](https://github.com/kyleve/Stuff/commit/327b3f58e6896ce72a037aef0462187ff78e711b) with the sample history available locally. Its selector matches the measured revision `d3955cb2652ddfaac117882db330357170bd15ad`. Both manifests match the experiment base `ddb0a85466d0ca8ee65e830a43f096e2fb72738e`.

For example, this previews the screen change in #506.

```sh
head=7a253841d6de9edcf5438ee7b2af07c80364e265
./test --dry-run --json --base "$head^" --head "$head"
```

Use the other `head` values in [selections.json](selections.json) for the remaining rows. That file preserves the full commit pairs, changed path counts, every selected and skipped name, host tests and fallback reasons. The command also prints the paths that led to each selection.

`--head` controls which paths changed. It leaves the checkout's package and project manifests in charge of interpreting those paths. Replaying from a newer checkout can therefore give different answers. No historical app had to build to produce this table.

## Corrections verified against main

Skipping many bundles is useful only if the right ones stay in the run. A separate comparison gave the old selector on `ddb0a8546` and the new one on `d3955cb26` the same real paths and manifests. Each row changes just the named input. Counts cover iOS bundles.

| Input | Before | After | Why the selection grew |
| --- | ---: | ---: | --- |
| `Where/WhereUI/Tests/Support/TestStore.swift` | 1 | 2 | Both `WhereUITests` and `WhereUISnapshotTests` compile it. |
| `Where/WhereUI/Tests/Support/SnapshotWorldFixture.swift` | 1 | 2 | The same two bundles share this fixture. |
| `Shared/StuffTestHost/Sources/AppDelegate.swift` | 0 | 26 | Every bundle using that host can be affected. |
| `Tools/InstallerKit/Site/src/components/EmptyState.astro` | 0 | 1 | Generated pages feed `ToolsSnapshotTests`. |
| `Tools/InstallerKit/stamp-installer-info.sh` | 0 | 28 | The build script has no narrow mapping. |
| `Tools/test_runner.py` | 0 | 28 | The runner itself can affect every bundle. |
| `.circleci/continue.yml` | 0 | 28 | CI configuration is a global input. |

## Execution evidence and limits

The [implementation record](01-selection.md#execution-record) reports 58 passing contracts, lint, shell and whitespace checks. The regressions include missing history, complete merge-base diffs, renames, deletions, untracked files and names containing spaces, Unicode or newlines. They also check that unsupported manifest expressions produce an error and that normal execution applies previewed filters. Independent review reproduced the six rows.

A separate simulator run of `./test CreditKitTests --no-generate` passed 11 tests on iPhone 17 with iOS 27.2. The build took 50.230 seconds and testing took 12.908 seconds. The normal architecture and host checks passed. This was a single smoke run with an explicit bundle.

The six rows are previews. A skipped bundle may contain very few tests, and a chosen scheme can still compile its code. We did not measure the number of individual tests saved, compare elapsed times or observe CI charges for these selections.

## Decision

We kept the local preview. Before using it in CI, we wanted to know whether skipping tests would actually shorten a worker's run and how a partial pass would affect reuse of full validation on main.

A separate [100-PR cost study](https://github.com/kyleve/Stuff/pull/556) reproduced all six selections. It also found the [registered artwork omission](01-selection.md#the-installer-artwork-exception). None of its 100 landed diffs changed that artwork. The study modeled potential savings and recommended trying a fixture cache first. The PR closed without merging. Its [pinned report](https://github.com/kyleve/Stuff/blob/92f9817df8fe66ce602e98e5a82b72bb03fd6f65/Plans/2026-11-21-ci-selection-cost/RESULTS.md) remains available.

Two later changes reduced CI work while retaining full iOS coverage. The [installer fixture cache](../2026-11-21-installer-snapshot-fixture/README.md) reuses generated pages, and [snapshot inventory validation](../2026-11-21-snapshot-inventory/README.md) uses the unit simulator. At `e7f6b738b` the [CI policy](../../Tools/AGENTS.md#ci-selection) still makes its own decisions about documentation and verified merges. The local bundle list does not narrow a required iOS run.
