# 01 — Share immutable snapshot paths

- Status: complete
- Depends on: none
- This step covers [R-01, R-02, R-04 and R-05](README.md#outcome-and-requirements) and respects X-01 and X-02.

## Summary

Separate snapshot fixtures rebuilt identical region outlines for different themes.

1. **Reuse immutable paths across captures.** A fixture and its views look up the same artwork.
2. **Keep display state private to each fixture.** Changing one watermark leaves the others alone.

## How a view gets the same path as its fixture

The cache already existed. On a miss it asked RegionKit for outlines, simplified them as needed and built a path. Another caller could fill the same entry while the actor awaited RegionKit, so the actor checked the key again when it resumed. It also checked cancellation before building and storing the result.

The problem was that a fixture could fill one cache while a nested Broadway root supplied a different one to the view. In `c42e9456d`, [PreviewSupport](../../Where/WhereUI/Sources/Preview/PreviewSupport.swift) gained one DEBUG cache per process. The [snapshot helpers](../../Where/WhereUI/Sources/Preview/WhereSnapshot.swift) inject it outside the root so the root can see it. Explicit artwork loaders and [Duo fixtures](../../Where/WhereUI/Sources/Developer/DuoLayout/DuoLayoutSnapshotFixture.swift) use the same instance.

The diagram follows cache ownership as shipped in [PR #515](https://github.com/kyleve/Stuff/pull/515). It leaves out rendering and comparison.

```mermaid
flowchart TD
    P["PreviewSupport owns one snapshot cache"] --> H["Single and theme snapshot helpers"]
    P --> D["Explicit loaders and Duo fixtures"]
    H -->|"Inject into environment"| B["Broadway root"]
    B -->|"Pass inherited cache through nested roots"| V["View artwork task"]
    D --> C["Same RegionOutlinePathCache actor"]
    V --> C
    C -->|"Miss for region and resolution"| G["RegionKit supplies outlines"]
```

A [Broadway root](../../Where/WhereUI/Sources/Shared/WhereStylesheet.swift) with no inherited cache still uses its own. Independent app roots and standalone previews can therefore start fresh. Each CI process also starts fresh. Tests of initial loads continue to create empty caches.

A cache hit still leaves the [artwork task](../../Where/WhereUI/Sources/Shared/RegionArtworkTask.swift) responsible for publishing the result. The [model tests](../../Where/WhereUI/Tests/RegionArtworkModelTests.swift) cover cancelled and superseded requests. This step left those rules and the timing of the five providers' callbacks alone.

## What the mounted tests established

[RegionArtworkTaskTests](../../Where/WhereUI/Tests/RegionArtworkTaskTests.swift) checks the actor that actually reaches a view. Nested roots see the same actor with or without explicit injection. Two independent roots get different defaults. Both snapshot helpers deliver the shared actor.

The test then clears the first model and checks that the other models still have artwork. This proves independence when the caller supplies independent models. The [forecast fixtures](README.md#what-still-applies) already reused a model across panels.

The first build needed a missing WhereCore import. After that correction, 18 focused tests passed. Review found that marking a local builder function as Sendable produced a warning that would become a Swift 6 error. An explicitly typed `@MainActor @Sendable` closure fixed it. The three hosted tests passed again without the warning.

## Execution record

We timed the same five tests before and after changing ownership. Both runs passed 63 captures with no retries. Capture names, dimensions, pixel and tile counts, and all 22 review diagnostics matched. The baseline spent 31.991 s in final settling and another 26.163 s in the later callbacks and their additional settling.

| Revision | What changed | Total capture time |
| --- | --- | ---: |
| [Parent #514](https://github.com/kyleve/Stuff/pull/514) at `c5cd82626` | Original caches | 65.589 s |
| `c42e9456d` | Shared paths only | 66.223 s |

The second run took 0.634 s longer, about 1%. One pair gives us no evidence of a speedup. We kept the change because it lets a fixture and its views reuse paths on demand. We then tested whether the repeated waits explained the time.

### Commands used in November

The first command ran on the parent with host checks enabled. We added `--skip-host-tests` for the second image run and both runs in [plan 02](02-preparation-hooks.md). Each invocation used its own `TEST_WORKDIR`.

```sh
./test --no-generate --timings --review --record never \
  --only WhereUISnapshotTests/AppearanceSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/LocationForecastSummarySnapshotTests \
  --only WhereUISnapshotTests/LocationForecastPanelSnapshotTests \
  --only WhereUISnapshotTests/LocationsBackgroundSnapshotTests \
  --only WhereUISnapshotTests/RegionWelcomeCardSnapshotTests

./test --no-generate \
  --only WhereUITests/RegionArtworkTaskTests \
  --only WhereUITests/RegionArtworkModelTests \
  --only WhereUITests/RegionOutlinePathCacheTests \
  --only WhereUITests/LocationForecastArtworkLoaderTests \
  --only WhereUITests/LocationsBackgroundArtworkTests

./test --no-generate --skip-host-tests --only WhereUITests/RegionArtworkTaskTests
```

The architecture checks, `./swiftformat --lint`, `./sf-symbols --lint` and `git diff --check` passed.

## Resume point

Complete. The merge includes this change and [plan 02](02-preparation-hooks.md), which tested all image suites because the shared helpers reach beyond these five providers.
