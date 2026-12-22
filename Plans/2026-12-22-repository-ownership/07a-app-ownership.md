# 07a · Find app inputs once

**Status** · `executing` · Depends on [04](04-apple-and-specifications.md), [06](06-ci-and-distribution.md). Follows [07](07-app-requests.md) in delivery order.

A change to Where’s build stamp should select Where. A change to RegionViewer should not rebuild Where just because they share a directory. [US-01–03, R-01–03, R-11 and R-14](README.md#requirements) apply.

Assume the previous Where change already shipped. A pending change since the last release still needs its archive.

| Edit | Native validation | Automatic Where archive |
| --- | --- | --- |
| Where build stamp | Include hosted Where tests | Build |
| RegionViewer source with no reverse consumers | Keep fallback if no tests cover it | Skip |
| Unknown build script | Full | Build |

## Layout and dependencies

On December 22 the owner approved `Apple/Apps/<Product>/App` as the shipping app directory. Keep libraries, extensions, tools and developer apps beside it. Move `Apple/Apps/Where/Where/` to `Apple/Apps/Where/App/` with callers, resources, artwork, documentation and path-sensitive guards. Keep `Apple/Apps/Where/install` and `Apple/Apps/Where/archive` in place. Mr Review’s agent owns its move. Apply the same convention to Throw when integrating its branch. A server-only checkout can have a product directory without the Mr Review iOS app.

Extract the SwiftPM and Tuist input graph from [test selection](../../Tools/Testing/test_selection.py) for shared use by tests, [archives](../../Tools/InstallerKit/installer_dependencies.py) and the ownership audit. Use roots for family names and graph edges for consumers. Cover declared build scripts, generated resources and attribution outputs. Discover attribution configurations beside targets. Explain affected products in text and JSON. Preserve additive exceptions, both sides of moves, extension dependencies, last-release comparisons and full fallback. Follow [X-01–05](README.md#not-required-and-explicitly-avoided).

## Verification and recovery

Compare normalized targets, tests, resources and commands before and after. Prove with multi-app Git fixtures that shared consumers survive, unrelated developer edits skip and unknown inputs widen coverage. Rehearse workspace generation, test selection, signing preflight and attribution without signing. Coordinate any outstanding path change with the product owner. No edits to another agent’s branch.

## Steps

1. Record the SwiftPM and Tuist inventory at `9ecbb93ff`. On December 22 [#813](https://github.com/kyleve/Stuff/pull/813) was open and the reader lived on [#714](https://github.com/kyleve/Stuff/pull/714). Keep the registered paths for unmerged products until their tooling lands. Move Where with its literal project paths, Bumper rules and mutation tests, artwork, guides and wrapper fixtures. Compare every tracked file after normalizing the old host prefix. Leave identifiers, schemes and icon assets unchanged.
2. Extract target parsing, path ownership and dependency traversal at the existing graph boundary. Make a local script path a build input. Associate a discovered attribution manifest with the target consuming its generated file. Unknown generators still widen. Keep the active graph on the Mac. Trusted archive selection must never execute a PR manifest.
3. From the root run `./ide --no-open`, `./test --architecture-only`, `./test WhereTests`, `./attribution --check`, `./icons --list`, `./sf-symbols --lint`, `./sync-agents --check` and `./test --audit-ownership --json`. Check the [installer](../../Tools/InstallerKit/AGENTS.md) and [tool](../../Tools/AGENTS.md) contracts. Compare `./test --explain` with JSON for shared, developer-only, script and unknown edits. Verify graph, selection and archive tests through `python3 -m Tools.Testing.tool_tests --group Testing --group InstallerKit`.

Revert a path move with all its consumers. On lost edges, retain broad execution and correct discovery before introducing skips.

## Resume point

Start at the tracked Where inventory. Recheck the registration boundary with 07b after the move.
