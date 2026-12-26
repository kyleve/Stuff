# 02 — Locate adaptive fixture preparation costs

- Status: complete
- Depends on: None. This experiment used the same serial baseline as [plan 01](01-adaptive-floor.md).
- Covers Q-02 under [R-01–R-04 and X-01–X-03](README.md#outcome-and-requirements).

## Summary

Two preparation calls per adaptive image made the same load look like duplicate work.

1. **Keep both callers.** Preparing 39 images involved 78 calls but only 39 loads.
2. **Focus further investigation on demo data.** Creating and seeding the scope took over half the measured preparation time.

## Where the two calls came from

We saw 78 calls to prepare 39 adaptive snapshots. One caller could spend about a second yielding while the other loaded the view. If the two callers were getting in each other’s way, we might save time by changing how they waited. If building the data itself took that second, changing the wait would buy little.

## Why two calls could represent one load

In the [November fixture](https://github.com/kyleve/Stuff/blob/7908ae719494d0f29ff614c6b415284b34855724/Where/WhereUI/Sources/Developer/DuoLayout/DuoLayoutSnapshotFixture.swift), each configuration owned a model, navigation state and an outline cache. The mounted scene called `prepare()` so it could display its content even in a preview. The capture hook called the same method so the test could wait for the content before checking pixels.

Both callers used the same model for that image. While one built the world, the other could observe the loading state and yield until it changed. They could also overlap while requesting artwork. Adding the two callers’ elapsed times would count some of the same second twice.

## What building the world cost

We left both callers in place and temporarily timed `DuoLayoutSnapshotFixture.prepare()` and [WhereFlyoverWorld.build()](../../Where/WhereUI/Sources/Developer/Flyover/WhereFlyoverWorld.swift). Building a world seeds the demo scope, starts a session with those services and activates the report that the tabs display. The fixture then requests outlines for the regions in the report at each needed resolution.

The [1.5-second baseline](01-adaptive-floor.md#execution-record) passed all 61 images without retries. The 39 adaptive captures spent **46.159 seconds** in preparation. To see what happened without the second caller, a temporary test built five more fresh worlds with just one caller and no mounted scene.

| Work timed | 39 mounted worlds | 5 isolated worlds |
| --- | ---: | ---: |
| Create and seed the scope | 24.776 s | 3.068 s |
| Start the session | 10.252 s | 1.271 s |
| Activate the report | 5.210 s | 0.641 s |
| Average per world for these three stages combined | 1.032 s | 0.996 s |

The isolated test spent 4.985 seconds loading in total, with a median of 0.926 seconds per world. Artwork took another 0.148 seconds. No caller had to yield to another load. Construction still took about a second. Removing the mounted scene also changed the workload, so the small difference cannot be attributed to polling alone.

## Why we stopped there

We planned to try up to two changes if the timings pointed to redundant work. The isolated result gave little reason to change how the callers waited. Scope creation alone accounted for more than half the mounted preparation time. Making that much cheaper would mean investigating how we seed or reuse data.

This experiment required a fresh world for each configuration, the same services and report contents, and unchanged preview startup, failure handling and cancellation. Substituting lighter data or sharing a mutable world would have changed those conditions. We kept the lifecycle and preparation APIs intact. That left no shared change to verify in other image suites or lifecycle tests.

The isolated command passed one temporary test with five preparations and no images. We removed it and the timers before the [clean capture repeat](01-adaptive-floor.md#how-we-chose-the-duration).

```sh
./test --no-generate --skip-host-tests --only 'WhereUISnapshotTests/MainTabsSnapshotTests/isolatedPreparationProfile()' --timings --record never
```

## What later changed

The user separately approved [sharing initialization](../2026-11-17-shared-snapshot-world/README.md) in selected image tests. At `e7f6b738b`, [MainTabsSnapshotTests](../../Where/WhereUI/SnapshotTests/MainTabsSnapshotTests.swift) supplies [SnapshotWorldFixture.shared.load](../../Where/WhereUI/Tests/Support/SnapshotWorldFixture.swift). Each [adaptive fixture](../../Where/WhereUI/Sources/Developer/DuoLayout/DuoLayoutSnapshotFixture.swift) still owns its loading and selection state. The scene and capture hook still both call `prepare()`.

[MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) overrides the shared loader for the three narrow windows. Reusing an already loaded world changed native tab geometry there even after waiting 1.5 seconds. Ordinary previews also build fresh worlds. [SnapshotWorldFixtureTests](../../Where/WhereUI/Tests/SnapshotWorldFixtureTests.swift) covers caller cancellation and retry after a failed shared load.

## Resume point

Independent review agreed that the measurements gave little reason to change how the callers waited. [PR #514](https://github.com/kyleve/Stuff/pull/514) merged the evidence from `99db9c887` without a preparation change. The broader investigation belongs to [STU-121](https://linear.app/kve/issue/STU-121). The 39 fresh builds above describe the original experiment only.
