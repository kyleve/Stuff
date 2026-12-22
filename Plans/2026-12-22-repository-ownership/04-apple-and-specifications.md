# 04 — Organize Apple products and specifications

A developer should find an app’s libraries and extensions together, know which libraries are shared and still run the same test by name. A path move must not drop a widget, a generated resource, a model or a shared test helper.

- Status: outline
- Depends on: [03 · Developer tools](03-developer-tools.md)
- Shared context: [Overview](README.md)

## Intended outcome

Place shared modules in `Apple/Shared/` and product groups in `Apple/Apps/`. Keep each module’s sources, resources, tests and snapshot references adjacent. Put Where’s protocol specifications under `Specifications/Where/`, retaining concern names and automatic checks. Include MrReview only if present on main at migration time. Its pending PR is not a prerequisite.

### One family after the move

Illustrative paths for Where. Translate the source roots inside the project file and keep the manifest at its existing location.

| Current path | Proposed path |
| --- | --- |
| `Apps/Project.swift` | `Apps/Project.swift` |
| `Where/Where/Sources/` | `Apple/Apps/Where/Where/Sources/` |
| `Where/Where/Tests/` | `Apple/Apps/Where/Where/Tests/` |
| `Where/WhereCore/Tests/` | `Apple/Apps/Where/WhereCore/Tests/` |

## Known design and assumptions

1. Export a reference inventory from [SwiftPM](../../Package.swift), [apps](../../Apps/Project.swift), [test targets](../../Tests/Project.swift) and [schemes](../../Workspace.swift). These manifests remain authoritative. Prefer keeping their entry paths stable. Distinguish the repository’s `Apps/` project from the new product source directory.
2. Move one independently buildable family at a time. Update repository-relative Tuist paths, scheme and test-host references, Bumper boundaries, signing and audience inputs, registered artwork, generated resources, backup and region tooling, localization, icons, attribution, LFS rules, instructions and CI consumers in the same slice. Allow expected path translations only. Track any dependency on a branch that has not landed.
3. Move specifications as a separate coherent slice. Inspect the shared TLA root, pinned Git tree readers, `./tla-check`, concern manifests, [review visualization paths](../../.mrreview/review.toml), capture tools, guidance and tests. Compare the entire old and new concern catalogs. A root change or ambiguous deletion requires full discovery. An empty result cannot stand in for missing models.

### Verify the hosted iOS boundary

Reconcile [the inventory](01-explain-ownership.md#the-ios-provider-is-mandatory) after translating roots. Keep hosted iOS builds, tests, simulator inventory and captures on CircleCI. Preserve named gates for audience builds and archives. Verify each ordinary and focused route still points to the correct CircleCI job and each suite reaches the right worker exactly once. Keep Mac Catalyst and host checks separate. A GitHub controller can request iOS work but cannot attest to execution on its own.

## Evidence of success

Compare the normalized before and after graph by product, target, dependencies, host, resources, bundle identity, ordinary and snapshot inventories, shard suites and model concerns. Replay test, production, shared fixture, icon and model edits using translated paths. Require the same consumers and explanations apart from path labels. Check both sides of cross-root moves.

Regenerate with `./ide --no-open`. Exercise `./test --architecture-only`, `./snapshot-shards check`, ordinary and snapshot coverage through `./test`, and the whole model catalog through `./tla-check`. Check installer preflight without distribution. Verify LFS object identity and reviewed images. Exercise the nightly and manual handoffs with a mismatched CircleCI revision and a missing runtime. Both must fail to establish iOS coverage. Keep UI and protocol behavior unchanged. Revert a failing family together with its manifest changes and regenerate. Do not legitimize a changed inventory by resetting baselines.

## Questions and refinement trigger

After 03, inspect the actual app roster, residual product tools, supported build pins and affected deployment rules. Obtain a complete current inventory and identify any hidden build or signing inputs before sequencing moves. Reassess protocol verification if an implementation would change modeled behavior. [Q-02](README.md#q-02) applies to unsafe omissions.

## Requirement references

[US-02 and US-03](README.md#user-stories) require [R-07](README.md#requirements), with R-01 through R-04 guarding consumers and uncertainty. R-09, R-10 and X-05 constrain execution.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. No changes to products, protocols or release behavior. No dependency on a future app merge.

## Decisions and revisions

2026-12-22 — The owner chose to move Apple code after establishing the Web and Tools migration patterns. Exact family order depends on the current graph.

## Resume point

After 03, capture the reference graph and model catalog. Refine this outline before moving any paths. Implementation has not started.
