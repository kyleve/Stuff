# 06 · Separate RegionKit conversion from adoption

- Status: outline
- Depends on: [02](02-boundary-trials.md)
- Shared context: [Overview](README.md)

## Summary

Checking or rebuilding a region candidate should leave the installed geometry untouched.

1. **Check a data change offline.** Pass `--check` to [the generator](../../Apple/Apps/Where/RegionKit/README.md#regenerating) with Ruby, Swift and the checked-in inputs.
2. **Reproduce a candidate separately.** Use the pinned Python wheels and the original download cache.
3. **Keep replacement explicit.** Only adoption or regeneration may replace installed geometry.

## Known design and assumptions

Keep the geometry engine a low-level Swift library. It is a good boundary already. The [release command](../../Apple/Apps/Where/RegionKit/Tools/region_release.rb) and its launcher currently require one another. The [split from #818](inventory.md#keep-the-useful-parts-of-818) is a useful first change. The launcher calls the release command, which calls the generator. The generator can run without importing the release command.

| Producer | Output and next consumer | Test without |
| --- | --- | --- |
| Python GIS converter | Candidate containing normalized features, provenance lock and accuracy report. Replay reads the verified download cache. | Network in replay, app target or install rights |
| Offline generator | Staged `regions.json`, geometry and artwork from locked inputs, aliases, European sources and the Swift simplifier | GIS wheels, network and a simulator |
| Release command | Validates the entire candidate and adopts normalized inputs and resources together, with recovery | Re-downloading or reinterpreting a failed release |
| Swift library and packaging | Catalog and 385 shipped geometry files in the framework. Consumers include Where, its extensions and RegionViewer. | Converter, raw sources or release credentials |

Keep the existing [release invariants](../../Apple/Apps/Where/RegionKit/AGENTS.md). Preserve IDs, order, source credit, tracking and display roles and the shared math. Extract a Swift geometry target only if it eliminates the [artwork compiler's source list](../../Apple/Apps/Where/RegionKit/Tools/region_artwork.rb) without making the generator depend on its own output. Folder references need their full contents represented in any future graph.

## Refinement trigger and resume point

This is technically independent of the installer. The owner chose the installer as the first follow-up, so compare both launchers afterward and run `--check` from the same normalized inputs. Prove a changed alias, one missing polygon, altered artwork source and an interrupted adoption independently. Validate the 17 GIS cases, ordinary command tests, runtime lookup and `WherePackagingTests`. Preserve [the documented offline path](../../Apple/Apps/Where/RegionKit/README.md#regenerating). Prove whether eliminating a language crossing preserves offline results [under Q-12](README.md#questions-and-resolutions) before replacing either generator language.

[US-02, US-03 and R-04–07](README.md#requirements) apply. Follow [X-01–03](README.md#not-required-and-explicitly-avoided). No boundary refresh, changed geometry, app relocation or format migration is required. No implementation started.
