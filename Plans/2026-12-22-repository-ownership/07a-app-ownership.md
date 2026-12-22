# 07a · Find app inputs once

**Status** · `outline` · Depends on [04](04-apple-and-specifications.md), [06](06-ci-and-distribution.md). Follows [07](07-app-requests.md) in delivery order.

A change to Where’s build stamp should select Where. A change to RegionViewer should not rebuild Where just because they share a directory. [US-01–03, R-01–03, R-11 and R-14](README.md#requirements) apply.

## Layout and dependencies

On December 22 the owner approved `Apple/Apps/<Product>/App` as the shipping app directory. Keep libraries, extensions, tools and developer apps beside it. Move `Apple/Apps/Where/Where/` to `Apple/Apps/Where/App/` with callers, resources, artwork, documentation and path-sensitive guards. Keep `Apple/Apps/Where/install` and `Apple/Apps/Where/archive` in place. Mr Review’s agent owns its move. Apply the same convention to Throw when integrating its branch. A server-only checkout can have a product directory without the Mr Review iOS app.

Extract the SwiftPM and Tuist input graph from [test selection](../../Tools/Testing/test_selection.py) for shared use by tests, [archives](../../Tools/InstallerKit/installer_dependencies.py) and the ownership audit. Use roots for family names and graph edges for consumers. Cover declared build scripts, generated resources and attribution outputs. Discover attribution configurations beside targets. Explain affected products in text and JSON. Preserve additive exceptions, both sides of moves, extension dependencies, last-release comparisons and full fallback. Follow [X-01–05](README.md#not-required-and-explicitly-avoided).

## Refinement trigger and resume point

After the label change is verified, refresh #813 and inventory the active manifests, tools and registrations before moving Where. Compare normalized targets, tests, resources and commands before and after. Prove with multi-app Git fixtures that shared consumers survive, unrelated developer edits skip and unknown inputs widen coverage. Rehearse workspace generation, test selection, signing preflight and attribution without signing. Coordinate any outstanding path change with the product owner. No edits to another agent’s branch.
