# 07a · Find app inputs once

**Status** · `complete` · Depends on [04](04-apple-and-specifications.md), [06](06-ci-and-distribution.md). Follows [07](07-app-requests.md) in delivery order.

A change to Where’s build stamp should select Where. A change to RegionViewer should not rebuild Where just because they share a directory. [US-01–03, R-01–03, R-11 and R-14](README.md#requirements) apply.

Assume the previous Where change already shipped. A pending change since the last release still needs its archive.

| Edit | Native validation | Automatic Where archive |
| --- | --- | --- |
| Where build stamp | Include hosted Where tests | Build |
| RegionViewer source with no reverse consumers | Keep fallback if no tests cover it | Skip |
| Unknown build script | Full | Build |

## Layout and dependencies

On December 22 the owner approved `Apple/Apps/<Product>/App` as the shipping app directory. Keep libraries, extensions, tools and developer apps beside it. Move `Apple/Apps/Where/Where/` to `Apple/Apps/Where/App/` with callers, resources, artwork, documentation and path-sensitive guards. Keep `Apple/Apps/Where/install` and `Apple/Apps/Where/archive` in place. Mr Review’s agent owns its move. Apply the same convention to Throw when integrating its branch. A server-only checkout can have a product directory without the Mr Review iOS app.

Extract the SwiftPM and Tuist input graph from [test selection](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/test_selection.py) for shared use by tests, [archives](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_dependencies.py) and the ownership audit. Use roots for family names and graph edges for consumers. Cover declared build scripts, generated resources and attribution outputs. Discover attribution configurations beside targets. Explain affected products in text and JSON. Preserve additive exceptions, both sides of moves, extension dependencies, last-release comparisons and full fallback. Follow [X-01–05](README.md#not-required-and-explicitly-avoided).

## Verification and recovery

Compare normalized targets, tests, resources and commands before and after. Prove with multi-app Git fixtures that shared consumers survive, unrelated developer edits skip and unknown inputs widen coverage. Rehearse workspace generation, test selection, signing preflight and attribution without signing. Coordinate any outstanding path change with the product owner. No edits to another agent’s branch.

## Steps

1. Record the SwiftPM and Tuist inventory at `9ecbb93ff`. On December 22 [#813](https://github.com/kyleve/Stuff/pull/813) was open and the reader lived on [#714](https://github.com/kyleve/Stuff/pull/714). Keep the registered paths for unmerged products until their tooling lands. Move Where with its literal project paths, Bumper rules and mutation tests, artwork, guides and wrapper fixtures. Compare every tracked file after normalizing the old host prefix. Leave identifiers, schemes and icon assets unchanged.
2. Extract target parsing, path ownership and dependency traversal at the existing graph boundary. Make a local script path a build input. Associate a discovered attribution manifest with the target consuming its generated file. Unknown generators still widen. Keep the active graph on the Mac. Trusted archive selection must never execute a PR manifest.
3. From the root run `./ide --no-open`, `./test --architecture-only`, `./test WhereTests`, `./attribution --check`, `./icons --list`, `./sf-symbols --lint`, `./sync-agents --check` and `./test --audit-ownership --json`. Check the [installer](../../Tools/InstallerKit/AGENTS.md) and [tool](../../Tools/AGENTS.md) contracts. Compare `./test --explain` with JSON for shared, developer-only, script and unknown edits. Verify graph, selection and archive tests through `python3 -m Tools.Testing.tool_tests --group Testing --group InstallerKit`.

Revert a path move with all its consumers. On lost edges, retain broad execution and correct discovery before introducing skips.

## Outcome

[#814](https://github.com/kyleve/Stuff/pull/814) moved the 32 tracked host files intact in `e92051dc2`. After normalizing the directory prefix, the 84 graph nodes, 30 bundles, one host test and 18 resource entries matched the baseline. [Shared graph discovery](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/native_graph.py) in `9f6acde87` added the build stamp to Where’s inputs. The attribution configuration now follows the target that consumes its output. [#813](https://github.com/kyleve/Stuff/pull/813) landed during execution. The branch incorporated it in `07c6faabe` and uses the new reader host.

`./ide --no-open`, architecture checks, 53 Where tests on iOS 27.2, the Flyover command fixtures, symbol lint, agent sync and the offline 36-credit report passed. The icon listing matched byte for byte. The ownership audit checked 4,540 files in 1.56 seconds with no violations. It reported 186 gaps, up from 183. The script and manifest now have owners. Five new tool paths still take the conservative route.

| Input exercised | Observed coverage |
| --- | --- |
| Where build stamp | `WhereTests` and a Where archive |
| RegionViewer source | No shipping product, full tests when no test reaches the source |
| Shared core in the two-app fixture | Both products, including the extension path |
| Unknown script | Full tests and archives |
| Edited executable with a mode change | Full coverage |

The staged graph passed 51 command and graph cases. Review found that a shared script input could disappear from the graph and that a server target could use a library outside the reader directory. `b36b4f7c5` covers both paths. Tests include two Swift argument layouts, a computed input and an indirect file list. Unknown expressions cannot prove a skip. Trusted main also checks direct Tuist dependencies against the package manifest and lockfile. The separate reader fixture reached its pinned Sparkle dependency and 32 nodes. The real Where archive reached 45 nodes. In a built checkout, Git also reported ignored SwiftPM repositories for a recursive query. `610594682` restricted the archive query to tracked configurations and verified that a modified configuration still prevents skipping.

## Resume point

Delivered in [#814](https://github.com/kyleve/Stuff/pull/814) under the [07a–c revision](README.md#review-and-delivery). Keep the full fallback for gaps. Follow the [registration outcome](07b-app-registration.md#outcome) for branch-only hosts.
