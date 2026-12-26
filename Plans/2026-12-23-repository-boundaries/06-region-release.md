# 06 · Separate RegionKit conversion from adoption

- Status: outline
- Depends on: [02](02-boundary-trials.md)
- Shared context: [Overview](README.md)

## Summary

Checking or rebuilding a region candidate should leave the installed geometry untouched.

1. **Check a data change offline.** Pass `--check` to [the generator](../../Apple/Apps/Where/RegionKit/README.md#regenerating) with Ruby, Swift and the checked-in inputs.
2. **Reproduce a candidate separately.** Use the pinned Python wheels and the original download cache. Only adoption can replace installed inputs with the candidate.
3. **Make the Ruby dependencies reviewable.** Revisit package interfaces and dependency checks when refining the generator and release tools.

## Which commands can change installed geometry?

| Operation | What it writes |
| --- | --- |
| `--check` | Temporary comparison files only. Report an interrupted adoption without resuming it. |
| `--refresh` or `--replay` | A separate candidate directory. Refresh also populates the download cache. |
| No arguments | First recover any interrupted adoption, then regenerate the installed resources offline. |
| `--adopt DIR` | Verify the candidate and install its normalized inputs and generated resources together. |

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

Revisit [Q-27](README.md#questions-and-resolutions) here if this is the next Ruby-heavy change. Compare public entry points, declared dependencies, cycle checks and forbidden imports with [the Python trial](04.1-python-boundaries.md). Use [the existing gem experiment](experiments.md#ruby) as a control. The choice of Ruby tooling remains open.

Start with [the five-file Ruby extraction](README.md#research-and-evidence). Compare the original and proposed launcher against the same normalized inputs. In a fresh Ruby process run the offline generator with the release command unavailable. Retain a test that fails if the generator loads release code, even indirectly. Compare all 385 geometry files, the 79 catalog nodes and artwork against the unchanged baseline. Run `--check` with installed outputs read-only. Changing an alias or removing a polygon must still be detected.

Then exercise a changed artwork source and interrupted adoption. Validate the 17 GIS cases, ordinary command tests, runtime lookup and `WherePackagingTests`. Preserve [the documented offline path](../../Apple/Apps/Where/RegionKit/README.md#regenerating). Resolve [Q-12](README.md#questions-and-resolutions) by comparing offline results and recovery before replacing either generator language. The Ruby import fix can stand on its own.

[US-02, US-03 and R-04–07, R-12, R-14](README.md#requirements) apply. Follow [X-01–03](README.md#not-required-and-explicitly-avoided). No boundary refresh, changed geometry, app relocation or format migration is required. No implementation started.
