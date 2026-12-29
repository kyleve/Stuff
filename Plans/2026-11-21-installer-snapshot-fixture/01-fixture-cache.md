# 01. Build and measure the fixture cache

**Status: complete.** [PR #557](https://github.com/kyleve/Stuff/pull/557) met [R-01 through R-03 within X-01](README.md#what-the-trial-had-to-prove). This was the only step and had no prerequisite. The measurements below come from that trial.

## Summary

The test builder regenerated twelve offline installer pages even when the site inputs had not changed.

1. **Reuse verified HTML on a cache hit.** The trial reproduced the original bytes and passed all 24 WebKit comparisons.
2. **Rebuild missing or damaged entries.** A failed render leaves the previous files intact.

## When a cache is worth keeping

Generating the same pages twice looked wasteful, but a cache adds work to every build. Even a miss has to look for an entry and upload a replacement. We agreed to keep reuse only if an ordinary hit saved builder time, delivered identical HTML and passed the existing WebKit comparisons.

## Baseline

We first checked whether the production [fixture generator](https://github.com/kyleve/Stuff/blob/327b3f58e6896ce72a037aef0462187ff78e711b/Tools/Tests/Fixtures/installer_update_site_snapshots.py) could reproduce its own output. With dependencies already installed, two local runs on the `327b3f58e` inputs took 4.439 and 3.983 seconds. Both matched the independently built #554 test bundle. All 24 reference PNGs were available for comparison.

The twelve pages occupied 19,340,117 bytes. The SHA-256 below identifies the trial fixture. Future site edits can legitimately change it.

```text
64197ba7b0c78f4cdb98ef63be54cd3ec87868ffc1759e28e51e1fa76f33dfe7
```

## How two checkouts agree on the inputs

Python can write bytecode into the source tree just by importing a module. Independent review caught an early key that included those files. Two clean workers could start at the same revision and still miss each other's cache entries.

The [helper](../../.circleci/installer_snapshot_fixture.py) now asks Git for tracked paths in the input set and hashes their names and working-tree bytes. The set includes InstallerKit, fixture sources, rendering and build helpers, workflow and project configuration, tool pins, workspace package manifests and lockfile inputs. It also records the Python runtime, platform, kernel release and machine architecture.

Some inputs live outside those directories. For example, the generated pages embed Where's light and dark app icons. Following the [installer registry](https://github.com/kyleve/Stuff/blob/3685c04e25080da1710eb037f546bf0eca4f661b/.github/installer-apps.json) and hashing each referenced file catches a new drawing saved under the old name.

The [regression tests](../../.circleci/Tests/test_installer_snapshot_fixture.py) move an entry to another checkout, change untracked bytecode and forbid npm. That must hit. Editing either icon, changing the renderer or tracking a new workspace manifest must change the key.

## Implementation and local verification

The [CircleCI builder](../../.circleci/continue.yml) restores a candidate and runs the helper. Under a lock, the helper checks the input fingerprint and recomputes the JSON's length and SHA-256. If anything is missing or disagrees, it runs `npm ci` and stages a production render. A failed render leaves the previous pair intact. Publishing the receipt last lets a later run detect mismatched files after an interruption.

The tests cover missing output, corrupt bytes, malformed receipts and retry after generator failure. CircleCI entries are immutable. If the remote entry itself is damaged, each worker can rebuild locally, but misses can recur until expiry or a change of key or cache namespace.

The [workflow test](../../Tools/Tests/test_flyover_workflows.py) checks that only `build-ios-tests` opts in. Xcode copies the verified JSON into the usual test bundle. The snapshot workers receive it with the compiled products. The local warm build log confirmed that the copy phase replaced its destination.

Both local Xcode paths delivered the baseline digest and passed all 24 comparisons on iOS 27.2. Checking both the file and the images mattered because WebKit could draw slightly different pixels from identical bytes.

| Local Xcode path | Images identical to the reference PNG | Other images |
| --- | ---: | --- |
| Ordinary generation | 20 | Four differed by at most 1/255 in a channel. |
| Copy verified fixture | 24 | None differed. |

With the corrected key and a warm npm download cache, local preparation took 8.065 seconds on a miss and 0.088 seconds on a hit. Neither timing includes CircleCI transfer. The PR also recorded 18 passing CircleCI helper tests and 20 passing workflow and selection tests, plus configuration, lint, SwiftFormat and guidance checks.

## CircleCI trial

Before caching, Xcode rendered the pages inside the snapshot build. Afterwards, the builder prepared them earlier. Adding the two steps puts rendering on both sides of the comparison. The two #557 heads differed in documentation and used the same fixture inputs.

| Ordinary large-Mac run | Preparation | Snapshot build | Combined | Change from #555 |
| --- | ---: | ---: | ---: | ---: |
| [#555 without caching](https://app.circleci.com/workflow/4d564cf3-6055-4f7d-8335-8ec870e3c961/job/54de3385-fff7-4e48-af42-f1680c346db8) | 28.720 s | 15.653 s | 44.373 s | — |
| [#557 miss, job 5036](https://app.circleci.com/workflow/19ab3f24-001b-465c-8483-8e6ab67568a4/job/6b37ed11-f9fc-4e43-b24c-a6ffec530a99) | 35.875 s | 11.575 s | 47.450 s | +3.077 s |
| [#557 hit, full run](https://app.circleci.com/workflow/2ac4fe06-ecb5-44bf-af06-7407d08595b3) | 1.884 s | 10.921 s | 12.805 s | **−31.568 s** |

The miss uploaded a 3.4 MiB zstd archive. The hit restored it and skipped npm and Astro. Both produced the baseline bytes for this CI input fingerprint.

```text
ba70b6cf27fb9498bc8ad26f93bf55cab5d777ec18fba292cd8671ce0c501246
```

| Preparation step | Ordinary miss | Ordinary hit | Separate restore probe |
| --- | ---: | ---: | ---: |
| Hash inputs | 0.405 s | 0.426 s | 0.500 s |
| Look up or restore | 0.379 s | 0.727 s | 0.918 s |
| Generate or verify | 34.414 s | 0.530 s | 0.511 s |
| Save or check for an existing entry | 0.677 s | 0.201 s | Omitted |
| Total | 35.875 s | 1.884 s | 1.929 s |

[Probe 5039](https://app.circleci.com/workflow/b61de2b1-56eb-4baa-a16a-f99b63c48033/job/4af30fe7-c1f9-4d19-90e0-d82583248689) isolated transfer on a fresh large Mac with the same Xcode 27.2 image. Its only code change was a temporary workflow entry point. It restored job 5036's bytes and stopped after verification, where the helper itself took 0.107 seconds. The ordinary hit above includes the save check and continued through compilation and simulator tests.

## Did the same tests run?

Both #557 heads passed all 17 applicable checks. The [PR comparison](https://github.com/kyleve/Stuff/pull/557) matched all 3,009 unit and 80 snapshot results to #555 by identity and outcome. All three runs handed off 1,453,637,632 bytes of test products.

WebKit captured all 24 installer images each time. The same 22 reported small differences from their references in all three runs. The differing pixel counts, bounds and maximum channel error of one level agreed across runs. That gave us a stronger comparison than a passing suite alone.

## Why total spending rose

Changing `Project.swift` triggered full snapshot inventory validation on both #557 heads. At the time, that check occupied the large builder for over 100 seconds. Other build and simulator timings also varied.

| Run | Inventory check | Builder credits | Full native workflow credits |
| --- | ---: | ---: | ---: |
| #555 | 0.3 s | 1,377 | 7,069 |
| #557 miss | 103.9 s | 2,138 | 7,765 |
| #557 hit | 108.5 s | 1,916 | 7,227 |

At nominal rates the comparable steps cost about 21 extra credits on a miss and saved about 210 on a hit. We replayed the actual input paths, including workspace manifests and registered artwork on both sides of each diff, over the [selection study](https://github.com/kyleve/Stuff/pull/556). Inputs stayed unchanged on 58 of 89 paid final diffs and 45 of 68 paid earlier heads.

If all 58 opportunities hit and the other 31 missed at those rates, the average saving would be about 130 builder credits per paid final run. A new runner image, expiry or eviction can turn an opportunity into a miss. The projected saving and unchanged coverage justified keeping the cache. No retry is pending. The [overview](README.md#what-changed-after-the-trial) distinguishes later changes to inventory validation and WebKit.
