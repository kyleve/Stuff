# Flyover

Flyover is a DEBUG-oriented SwiftUI browser for seeing an app's screens as one zoomable navigation map or a linear list.
Every card renders a real screen against state supplied by the host app.
It shows its push/modal relationships, and can carry local controls for switching variants or changing the state it displays.
Selecting a card opens a full-screen live inspector.

Flyover owns presentation, not app discovery or data.
The host supplies a typed catalog and must build its screen content from an isolated in-memory world.
Flyover never opens a store, persists preferences, or resolves app globals.
Its chrome resolves through Broadway's trait-aware `FlyoverStylesheet`.

## Daily web publication

The [export registry](../../../.github/flyover-apps.json) maps an app ID and title to one hosted snapshot test.
Where is the first adapter. Use `./flyover export --app where` to build a local viewer under `.build/flyover/where`.
The [daily workflow](../../../.github/workflows/flyover-daily.yml) runs at 09:23 UTC or by manual dispatch on `main`.

**Recording.** GitHub reserves the exact main commit with `flyover-run-<sha>` before starting one unsigned CircleCI Mac.
The Mac generates the workspace once and records each app in turn, without Node, signing credentials, shared build caches or a GitHub write token.
Each test has up to three attempts. A failed command discards its output, even if it appears complete.
After a passing command the worker verifies the clean commit, app ID, `phone-light` and `phone-dark` profiles, screenshots and thumbnails.
A failed validation or packaging step ends that app’s work.

**Publishing.** Each successful app gets one immutable `capture.zip` on the prerelease `flyover-capture-<app>-<sha>`.
It contains `manifest.json` and the declared PNGs. The [Pages build](../../../.github/workflows/installer-pages.yml) verifies the tag, digest and files, then builds the current viewer around the newest published capture for each registered app.
The manifest still shows the recording’s commit and time. Content hashes in image filenames keep browser caches from mixing captures.
The directory at `/flyover/` links to `/flyover/<app>/` beneath the Pages base URL. An app appears after its first publication.
Legacy `flyover-atlas-*` archives are ignored. The first new deployment can show an empty directory.

**Recovery.** A failed daily workflow can still publish healthy apps. For example, if Where succeeds and a second app exhausts its attempts, the controller requests Pages for Where and reports the other app’s failure. That app keeps its earlier capture.

- For the first recording or a newer commit, run **Daily Flyover Atlases** on `main`. A repeated request for a reserved SHA starts no Mac. Never rerun CircleCI directly or delete a reservation after an uncertain start. A missing result waits for another commit.
- If publication stopped with a complete draft and its commit is still main, start **Daily Flyover Atlases** on `main` with `recover_app` set to its ID. Recovery rechecks the original workflow attempt, tags, receipt and ZIP. It never records again or replaces an asset. If the proof is missing, leave the draft alone.
- A broken newest capture or viewer stops the combined deployment. Fix the input or source and [start a fresh Pages build](../../../Tools/InstallerKit/README.md#retry-a-pages-deployment). No Mac is needed to use an existing release.
- After a confirmed deployment, cleanup removes published captures older than seven days except each app’s deployed and newest releases. It keeps tags, drafts and unrelated releases. A cleanup failure leaves the deployment in place.

## Installation

Add the local product to a UI target:

```swift
.target(
    name: "YourUI",
    dependencies: [.target(name: "Flyover")],
)
```

## Quick start

```swift
import Flyover
import SwiftUI

enum Screen: Hashable {
    case home
    case details
}

let catalog = FlyoverCatalog(
    groups: [
        FlyoverGroup(
            id: FlyoverGroupID("main"),
            title: "Main flow",
            root: Screen.home,
            screens: [
                FlyoverScreen(
                    id: .home,
                    title: "Home",
                    variants: [
                        FlyoverVariant(
                            id: FlyoverVariantID("default"),
                            title: "Default",
                        ) {
                            HomeView()
                        },
                    ],
                ),
                FlyoverScreen(
                    id: .details,
                    title: "Details",
                    variants: [
                        FlyoverVariant(
                            id: FlyoverVariantID("default"),
                            title: "Default",
                        ) {
                            DetailsView()
                        },
                    ],
                ),
            ],
        ),
    ],
    transitions: [
        FlyoverTransition(from: Screen.home, to: .details, kind: .push),
    ],
)

FlyoverView(catalog: catalog)
```

## Catalog API

- `FlyoverCatalog` owns groups and forward transitions.
- `FlyoverGroup` gives a cluster a title and graph root.
- `FlyoverScreen` owns a viewport, optional grid override, navigation containment, variants, controls, and reset action. Screens receive an isolated `NavigationStack` by default so titles, toolbars, and destinations render with the frame. Use `.none` only for content that owns its navigation root or is not a screen, such as a widget.
- `FlyoverVariant` stores lazy overview and focused content builders. The common initializer supplies the same builder to both. A second initializer allows an optimized overview and fully interactive focused view. Existing `SnapshotCase` content can be adapted directly.
- `FlyoverTransition` records a `.push` or `.modal` edge. Incoming edges produce inferred Back or Dismiss cues.
- `FlyoverControl` supplies standard toggle, picker, slider, stepper, and action factories. The custom-controls view builder on `FlyoverScreen` handles richer typed controls without widening Flyover's model.

Catalog validation reports duplicate group and screen IDs, duplicate variant and control IDs within a screen, missing group roots, dangling route endpoints, duplicate routes, and conflicting explicit positions.
An invalid catalog renders a diagnostic instead of a partial map.

## Presentation

The bottom bar switches between canvas/list modes and controls zoom, device, orientation, color scheme, Dynamic Type, contrast, layout direction, and bold text.
These settings are kept only for the current Flyover session and are applied to screen content through SnapshotKit's trait renderer.
Device-sized previews apply the selected phone or tablet idiom and orientation size classes.
Fixed-size component previews inherit the host layout traits.
On compact widths, the bar scrolls horizontally so every control remains reachable.
Flyover seeds its own Broadway root for chrome.
Registered screen content keeps the isolated styling environment supplied by its host app.

Overview content deliberately ignores hit testing so dozens of embedded navigation stacks cannot compete with the canvas.
Its controls stay live.
Open a card's inspector for native scrolling, navigation, buttons, and forms.
The canvas live-loads the six visible frames nearest its viewport center after 200 milliseconds without viewport movement.
Existing previews remain live while they stay in that set. Departed previews unload immediately.
Panning and zooming defer replacement previews until movement settles, which limits repeated view and model construction.
Other cards remain lightweight placeholders.
Requesting one manually replaces automatic loading with that single pinned preview until it is paused.
Opening the focused inspector unloads the underlying canvas previews.
Variant builders are deferred and serialized, with a render opportunity between builds, so expensive preview-model construction cannot accumulate in one SwiftUI update.
Cancelled queued requests finish without waiting for the active builder. Cancellation does not release another request's loading slot.
The canvas also tracks the latest nonempty set of visible variant/generation loads.
Snapshot capture awaits that production loading signal before intrinsic measurement, so a slow runner cannot size or capture a partially loaded canvas.
Viewport or variant changes supersede stale completions.

Groups form a top-aligned horizontal shelf while each group's navigation graph continues from left to right.
Automatic screens at the same graph depth stack up to four rows before continuing in a new column, keeping broad catalogs from producing an excessively tall canvas.
Each automatic route depth is marked by one labeled band spanning all of its overflow columns, so horizontal packing does not hide navigation depth.
Screens with no route from their group's root are collected in a separate **Unlinked** band rather than presented as a false navigation depth.
Explicit `FlyoverPosition` values remain exact and may intentionally exceed that automatic limit.
The initial canvas zoom fits the first group to the available width so its cards are immediately legible.
Connectors use vector paths and text views. Large catalogs do not require a graph-sized bitmap texture, which can exceed GPU limits.
Reach later groups by horizontal scrolling.
Pinching or moving the zoom slider preserves the canvas point at the center of the visible viewport.
**Fit All** remains available for a whole-graph overview.

## App integration

Keep the catalog in the app UI module behind `#if DEBUG`.
Build and retain one catalog for the Flyover session so reevaluating the host view does not recreate its fixtures.
Build one isolated, in-memory world and inject that same world into every registered screen.
Do not activate it as the app's real scope or route it through global persistence.
Synthetic variants are appropriate for states the demo fixture cannot produce cleanly, such as empty, unavailable, or error content.

Present Flyover outside the app's ambient `NavigationStack`, such as from a `fullScreenCover`.
SwiftUI can promote navigation titles and toolbar items from several nested screen stacks into an ancestor stack.
A separate presentation domain keeps that chrome local to each frame.

Registration is explicit in version one.
Apps must colocate each screen's typed registration and outgoing routes beside the represented view.
Then keep their central catalog limited to grouping and assembly.
Swift macros cannot discover all conformers or navigation destinations across a module.
A generated source scan would add build ordering and cache invalidation complexity.

## Static web export

`FlyoverWebExporter` converts a DEBUG catalog into a static QA atlas. It writes
native PNG captures, card-size thumbnails, and `manifest.json`.
The exporter derives each thumbnail from its hosted native capture.
It does not render the SwiftUI content again. Astro builds the web shell.
The browser loads `manifest.json` over HTTP. Direct `file://` viewing is not supported. The
browser changes images and navigation state. It does not run SwiftUI or
serialize `FlyoverControl` actions.

The exporter creates thumbnails with longest-axis limits of 128, 256, 512, and 1,024 pixels.
Small captures omit duplicate sizes and never upscale. Every size shows the same crop.
A full-content thumbnail shows the top device viewport. The inspector and raw PNG link use the complete capture.

The viewer selects the smallest thumbnail that covers the displayed preview at the device pixel density.
Canvas zoom, window size, state, and profile changes update this selection.
Zooming out selects a smaller image again. The preload budget uses the selected thumbnail dimensions.

The exporter validates the complete plan before its first capture. The host
provides one stable string for each typed screen ID and one capture closure.
Stable IDs must be nonempty and unique. Variant IDs must also be nonempty and
unique within a screen. Image paths use generated ordinals, never these IDs.
Fixed viewports must have finite, positive dimensions. Invalid dimensions fail
before the exporter resets a screen, builds content, or captures an image.

Hosted variants have a `FlyoverExportPolicy` with a fixed viewport by default.
Snapshot-backed variants inherit their settle, readiness, and hook behavior.
This includes `prepareForCapture`, which the hosted PNG adapter runs before the
first capture settle. `onReadyToSnapshot` retains its post-settle behavior.
Their frame matrix must resolve to one capture extent: fixed, intrinsic,
full-content, or two-axis full-content. A mixed matrix has no resolved policy.
The app must supply an explicit policy before export.

Profiles are additive and keep request order. No profile matrix is generated.
The built-in IDs are:

- `phone-light`, `phone-dark`, `tablet-light`, and `phone-landscape`
- `phone-small`, `phone-xxxl`, and `phone-ax3`
- `phone-contrast`, `phone-rtl`, `phone-bold`, and `phone-voiceover`

The first profile is the initial web selection. An empty profile list becomes
`phone-light` followed by `phone-dark`. Fixed Flyover viewports keep their size
while profile traits still apply. Tablet and landscape profiles also apply an
explicit interface idiom and size classes to adaptive content.

**Record images without building a viewer** on a Mac with the pinned Xcode and simulator.
Choose a new output path. The capture includes the v1 manifest, PNGs, thumbnails and a local marker.
It can supply `dev` even if no viewer has ever been built.

```sh
./flyover capture --app where --output /tmp/where-images --profile phone-light
```

**Build a browsable site** with the shared web dependencies installed.
Both commands look up the selected app once. A [recording process](../../../Tools/Flyover/record.py) uses the [Apple runner](../../../Tools/Apple/xcode.py) to run just the registered method in `Flyover-<bundle>`. This keeps the normal renderer settings without preparing installer fixtures. Local recording generates the workspace. The daily worker reuses its prepared workspace. Lint runs separately.
Each `--profile` adds one capture profile. Omit the option for both default phone profiles.

```sh
./flyover export
./flyover export --profile phone-light --profile phone-dark
./flyover export --output /tmp/where-flyover --profile tablet-light
```

Export writes to `.build/flyover/<app>` under the caller's directory unless you specify `--output`.
Export, preview and dev [share the default app](../../../Tools/Flyover/flyover_preview.py), currently `where`.
To preview a different app, pass its export directory with `--output`.

Export stages the complete site and replaces only an existing
directory marked with `.flyover-generated`. A failed build or capture leaves the last
successful atlas unchanged. Before replacement, the command validates all
schema fields, references, image mappings, and generated PNG files. A repeated
in-repository export excludes its prior generated directory from dirty-build
metadata. A Git status error stops the export.
SIGINT and SIGTERM stop publication with status 130 or 143. Cleanup restores the
previous atlas if replacement has not committed. If Flyover cannot confirm that
the recorder stopped, it prints the staging path and leaves it in place. Check
that the process group has exited before removing that directory.

### Preview the export

The shell launcher delegates to `Tools/Flyover/flyover_cli.py`.
`Tools/Flyover/flyover_export.py` composes hosted capture and validation. `Tools/Flyover/flyover_publication.py` owns the directory replacement and recovery lifecycle.
The [tooling guide](../../../Tools/README.md) describes validation boundaries and recovery limits.

Serve the default export on this computer:

```sh
./flyover preview
```

The command selects a free port and prints the local URL and a [Tailscale link](../../../Tools/README.md#astro-development-previews) when available.
Devices with access to the port can see the screenshots. Press Control-C to stop the server.

Use `--lan` to open the preview to other devices on the local network:

```sh
./flyover preview --lan
./flyover preview --output /tmp/where-flyover --lan --port 8080
```

The command prints one URL for each network address that it finds. The other
device must be able to reach this computer. A macOS firewall prompt can appear.
Astro serves a private copy of the validated artifact. The copy contains only
the declared web assets, manifest, and images. It excludes unrelated files.
The copy rejects symbolic links and special files, including replacements during startup.

WARNING: LAN preview has no authentication or TLS. Any device that can reach
the computer can view the native screenshots. Stop and restart the preview
after each export.

For a static host, upload the contents of the generated directory. Put
`index.html` at the selected host root or subpath. The site needs no build step.
All site URLs are relative.

The manifest compatibility boundary is `schemaVersion: 1`. It contains the
application and build identity, profiles, precomputed canvas geometry, groups,
screens, routes, and image metadata. It contains no local source or account
paths. Image records retain the largest thumbnail path and pixel size.
The optional `thumbnailVariants` array declares smaller copies with their paths and pixel dimensions.
Legacy records without this array use their single thumbnail.
Schema-1 image data remains readable. Regenerate older exports before using the new preview command.
The generated `web-assets.json` lists Astro's emitted assets for validation and isolated previews.
The web shell uses the full capture
when thumbnail metadata is absent. Full-content sizing uses SnapshotKitTesting
limits and convergence rules. A sizing error stops the export. The exporter
never substitutes a viewport image.

The website opens the first catalog group in canvas mode. A floating control
dock keeps the canvas visible. The group panel and overview map move between
groups without recalculating the graph. The canvas keeps its position when a
state, profile, or panel changes.

Canvas and list views give an active thumbnail source to every visible screen.
The list can also preload nearby thumbnails. This preload targets six active
images and 24 million thumbnail pixels. Visible screens override both targets.
The inspector removes these sources while it shows one full-resolution capture.

Point to or focus a card to emphasize its connected routes. The site dims
unrelated cards and routes until the focus moves. Filters for groups, capture
extents, and route states stay in a separate panel.

Search opens a command palette. It matches group, screen, state, and connected
route names. A result opens its screen or fits its group. List mode shows the
same selection in grouped rows. State and profile changes update the native
image without changing the selected screen.

The inspector uses the full browser window. The image stays central while a
drawer supplies capture data and route links. Full-content images use a
device-width scroll area. The Fit and 100% controls change the image scale
without changing the capture.

Atlas controls, labels, and screenshots do not support browser text selection
or image dragging. Search text, screen titles, error details, and metadata
values remain selectable.

The browser hash stores the view, inspector screen, profile, and non-default
state selections for all screens. Reload, Back, and Forward restore these
values without opening the inspector for a canvas or list selection.
History navigation closes transient panels. Full-content and 100% image scroll
areas accept keyboard focus. Their arrow keys scroll the image instead of
changing screens. The site also supplies these keyboard controls:

- Press `/` or `Command-K` to open search.
- Press `F` to fit the complete canvas.
- Press `0` to fit the current group.
- Press `+` or `-` to change the canvas zoom.
- Press an arrow key, `[` or `]`, to move between inspector screens.
- Press `I` to show or hide the inspector details.
- Press Escape to close the inspector.

## Testing

### Web development

Install the shared web dependencies from the repository root:

```sh
mise exec -- npm ci
./flyover dev --output /path/to/capture-or-export
```

Astro updates the viewer after source changes. It copies only the validated manifest and images. Use `preview` to check the complete, previously built site instead.
Restart dev or preview after a new export. Both commands support `--lan` and `--port`.
The [web project guide](../../../Web/Flyover/README.md) describes the module boundaries and checks.
The generated directory needs only a static HTTP host. It needs no Node runtime or backend.

### Native tests

Run unit coverage with:

```sh
./test FlyoverTests
```

The visual canvas/list contract is owned by `FlyoverSnapshotTests` in the shared snapshot scheme.
Its full-canvas reference uses SnapshotKit's explicit two-axis full-content frame.
This keeps every horizontally shelved group visible at the same readable initial zoom:

```sh
./test --snapshots
```

## Snapshot case adapters

`FlyoverVariant.snapshots(id:snapshotCase:)` returns one lazy variant for a single-view
snapshot case, or one variant per cutsheet panel. Single-view IDs remain unchanged.
Cutsheet variants append their stable panel identity to the supplied ID. Panel
reordering therefore preserves variant identity. The adapter never hosts the entire
comparison sheet as one interactive screen.
