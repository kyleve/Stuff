# 10 — Separate RegionKit conversion, generation and shipped data

- Status: complete
- Depends on: [09](09-tool-sources.md)
- Shared context: [Overview](README.md)

## Deliverable

A contributor fixing the European boundary tests should run the GIS suite without rebuilding every app. A contributor editing the geometry simplifier needs both the native tests and the generator that compiles the same Swift file. Editing the bundled catalog must still reach Where and the backup upgrader.

## What does each check prove?

The Python converter prepares data. The offline Ruby command consumes previously prepared data and compiles the artwork exporter. It can reproduce every installed byte even if today's converter is broken. The proposed selection follows each of those paths separately.

```mermaid
flowchart LR
    P[Python converter] --> G[GIS fixture tests]
    I[Pinned inputs] --> R[Offline rebuild]
    A[Release or artwork] --> R
    S[Shared Swift sources] --> R
    S --> N[Native consumers]
    O[Shipped resources] --> R
    O --> N
    C[Catalog] --> B[Backup tests]
    C --> R
    C --> N
```

Arrows show required checks for an edit. The catalog is called out separately from other shipped resources. Existing inputs and consumers are shown with the proposed routing. Ordinary lint, Ruby command tests and failure handling are omitted.

## Steps

1. **Pin the baseline.** Read the [RegionKit contract](../../Apple/Apps/Where/RegionKit/AGENTS.md), [release procedure](../../Apple/Apps/Where/RegionKit/README.md#regenerating) and [artwork compiler](../../Apple/Apps/Where/RegionKit/Tools/Artwork/Sources/region_artwork.rb). Record the Python cases and Ruby command cases, installed source pins and output tree. Run the offline check first. Investigate pre-existing drift before moving anything.
2. **Map the moves before changing paths.** Record the following destinations and every caller in the migration fixture. All paths here are relative to `Apple/Apps/Where/RegionKit/`. Keep `Tools/generate-regions.rb` as the stable entry point and lock target. Plan to extract release implementation into `Tools/Sources/`, the Python converter and fixtures into `Tools/Boundaries/{Sources,Tests}/` with their pinned requirements, and the Ruby and Swift exporter into `Tools/Artwork/Sources/`. Keep Ruby discovery in `Tools/Tests/Commands/`. Preserve a single shared TinyWKB encoder. Keep the release journal, public Europe links and pinned source identity intact. Group private normalized inputs under `Tools/Boundaries/Inputs/` only where offline generation, replay and adoption (installing a prepared release) can move together. Leave published source paths stable. Shipped output stays in `Sources/Resources/{regions.json,Regions/}` relative to RegionKit.
3. **Move each consumer with its input.** Apply the layout from step 2 one component at a time. In the same commit as each move update relative requires, the copied checkout in `region_release_test.rb`, Swift compiler paths, Python imports, CI discovery and observation, release docs and active links. Share one data list of the nine Foundation sources between the compiler and selection. Test every list member and a newly added member. The CLI still locks the same file, stages before validation and recovers an interrupted adoption. Exercise adoption only in isolated fixtures.
4. **Register and verify the checks before narrowing.** Add the offline `--check` as an observed suite in GitHub Tool Tests with Ruby and `swiftc`. Preserve dedicated GIS discovery with Python 3.12 and its locked wheels. Include both checks in full, manual, nightly and fallback validation. Give plain `./test` the same affected commands. For GIS compare discovered case IDs with completed results so a green partial run cannot pass. Keep each check once per environment.
5. **Describe the few relationships code cannot express simply.** Extend [declaration validation](../../Tools/CI/Sources/ci_declarations.py) and the audit with a versioned additive list of known suite IDs. For example, `Tools/Boundaries/Inputs/.ciconfig` could add the offline reproduction check for a nested `release/` tree. Adoption replaces that entire tree with a fixed set of files. Keep the declaration in its stable parent so it survives replacement. Use this when a short statement is clearer than parsing Ruby or following a constructed path. Use actual compiler data for the Swift list. Keep version 1 `alsoTests` working. Validate against the discovered inventory, inherit ancestors, report provenance and redundancy, and reject unknown suites, unsafe files and conflicting keys. Read pinned and local trees. Changes to declarations require a full comparison. Preserve previous obligations across moves and deletions. In [documentation follow-up tests](../../Tools/CI/Sources/ci_followup.py), change an inherited declaration between the PR and merge trees and reject stale reuse.
6. **Route checks separately.** Today a path under RegionKit tooling can activate GIS setup and full native fallback. Teach local selection, Actions and CircleCI about bounded generator inputs. Check native overlaps before any shortcut. Separate extra obligations from proof that a directory has no other consumers. Remove the blanket widening for an unchanged valid declaration only when independent ownership and the complete consumer union are verified. Keep an unproven boundary broad. Keep Ruby tests for release, artwork and normalized input changes. Tie shared encoder changes to both Python and Ruby consumers.

## Acceptance and verification

Use the root commands below. Use the pinned tools and a fresh temporary environment. The GIS commands below target the proposed layout. Run them against the current paths first for comparison.

```sh
kit=Apple/Apps/Where/RegionKit
venv=$(mktemp -d)
mise exec python@3.12 -- python -m venv "$venv"
"$venv/bin/python" -m pip install --only-binary=:all: -r "$kit/Tools/Boundaries/requirements-boundaries.txt"
PYTHONPATH="$kit/Tools/Boundaries/Sources" "$venv/bin/python" -B -m unittest discover -s "$kit/Tools/Boundaries/Tests" -p 'test_*.py'
python3 -m Tools.Testing.tool_tests --group RegionKit --group CI --group Testing
mise exec -- ruby "$kit/Tools/generate-regions.rb" --check
./test RegionKitTests
./test --audit-ownership --json
```

| Requirement | Fixture or edit to preview with `./test --explain PATH --json` | Required outcome |
| --- | --- | --- |
| R-19 | Converter or `test_europe.py`, then a broken conversion fixture | Dedicated Python cases match baseline and catch the fault even when offline reproduction passes. An isolated fixture edit avoids unrelated native and site work after proof. |
| R-19, X-02 | Normalized bytes, source lock, alias or exporter. In a temporary copy alter one pin, leave an orphan output and interrupt adoption separately. | Ruby checks and offline reproduction detect drift. A pending journal stops `--check` without a write. Recovery restores a consistent release. The declaration survives both ordinary and interrupted adoption. Successful checks leave installed bytes unchanged. |
| R-19, R-03 | Shared simplifier, shipped geometry, then `regions.json` | Reproduction and all graph-selected native suites remain. Catalog also includes backup upgrade coverage. Run plain `./test` on the corresponding mixed fixture checkout and compare to the preview. |
| R-19, X-01 | Nested, removed, invalid and redundant declarations, missing compiler list, native glob overlap and a mixed generator plus app diff | Added consumers appear in text and JSON. Uncertainty widens. Invalid declarations, absent expected cases and known omissions fail. No new skip follows from a declaration alone. |

## Recovery

Keep path changes separate from selection. Restore broad coverage first if either inventory differs. Revert code and input moves together without touching installed resources, release pins or the journal. Follow the existing release recovery procedure for an interrupted adoption. Never refresh live data to fix a test.

## User stories and requirements

[US-01–03 and US-06](README.md#user-stories) use [R-19](README.md#requirements) to connect each input to real consumers. R-03 protects older declarations and unknown inputs.

## Not required and explicitly avoided

[X-01–03, X-06](README.md#not-required-and-explicitly-avoided) apply. No changes to geography, publisher data, licensing, bundle format or release semantics. No repository-wide generator framework or requirement to migrate unrelated generators.

## Decisions and revisions

On 2026-12-22 the owner approved the RegionKit split and small declarations when inference is unusually complex in [Q-15](README.md#q-15). See the [planning horizon](README.md#planning-horizon) and [shared constraints](README.md#shared-decisions).

## Progress

- [x] Complete the ordered steps and record the [short comparison](README.md#adding-a-project-after-phase-07).
- [x] Verify acceptance, review the diff and publish.

## Execution record

The offline check matched 385 geometries and 79 nodes before and after the moves. The installed source tree stayed at `5586692c1` and the normalized release at `04a3b01db`. A temporary broken conversion fixture failed GIS while offline reproduction stayed green. Verified 19 GIS cases including completion guards, 18 isolated Ruby command cases and 102 RegionKit tests on iPhone 17, iOS 27.2. The copied checkout preserves the real declaration across adoption and recovery. No live data was refreshed.

Pinned fixtures verify the union of old and new compiler inputs, a tenth Swift source, inherited rules and missing outputs. Review added native glob guards and kept model requirements when a declaration widens a route. The ownership audit found no violations. Guidance, shell and Swift formatting checks passed.

## Resume point

Complete on [#814](https://github.com/kyleve/Stuff/pull/814). See the [overview](README.md#planning-checkpoint).

## Outcome

An edit to `Boundaries/Tests/test_europe.py` went from 15 groups, 30 bundles and three sites to the GIS suite with no groups, bundles or sites. The exporter selects RegionKit and offline reproduction. The simplifier and catalog retain eight native bundles. The catalog also retains backup coverage. The separate Python completion check, pinned list and two observed commands account for most of the roughly 360 net production lines. The audit fell from 183 to 164 gaps.
