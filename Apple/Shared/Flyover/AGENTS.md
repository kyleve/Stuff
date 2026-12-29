# Flyover – Module Shape

Flyover is an app-agnostic SwiftUI developer browser for registered screen states and their push/modal relationships. See [`README.md`](README.md) for the public API and integration guide.

Read the root [`AGENTS.md`](../../../AGENTS.md) first. That file owns build, formatting, and global conventions.

## Scope & dependencies

- **Flyover may import SwiftUI, SFSafeSymbols, BroadwayCore/BroadwayUI, and SnapshotKit.** It must not import WhereCore, WhereUI, persistence frameworks, or any app module.
- **Keep the static exporter generic over `ScreenID`.** Accept the hosted PNG operation as a closure. Never import SnapshotKitTesting.
- **Keep the web shell under [`Web/Flyover/`](../../../Web/Flyover).** Do not make it an app-bundle resource or add remote assets.
- **Apps own their typed screen IDs, demo/synthetic state, catalog construction, and the DEBUG-only entry point** that hosts ``FlyoverView``.
- **Use English literals for strings** in this developer-only shared tool. An app localizes the entry point it adds to its own UI.

## Invariants

- **Keep catalog registration explicit and typed.** Do not add source scanning, build scripts, or macros without revisiting the API and build-cost tradeoff.
- **Present Flyover outside an ambient `NavigationStack`.** Use a separate presentation domain such as `fullScreenCover`.
- **Route Flyover appearance through `FlyoverStylesheet`.** `FlyoverView` seeds its Broadway root so the tool renders independently of its host. Follow the repo [`building-ui`](../../../.agents/skills/building-ui/SKILL.md) skill for the general stylesheet, layout, accessibility, preview, and snapshot rules.
- **Keep overview screen content inert.** Enable native interaction only in the focused inspector. Per-frame controls remain interactive in both modes.
- **Frame trait-hosted content at its unscaled viewport before overview scaling.** Keep navigation titles, toolbars, and full preview content inside that viewport.
- **Give every screen a `NavigationStack` by default** so its navigation chrome renders in the frame. Use `.none` only for self-contained navigation roots and non-screen surfaces.
- Adapt snapshot cases with `FlyoverVariant.snapshots`. Keep each cutsheet panel in its own variant with a stable panel-derived ID.
- **Keep variant content builders lazy.** Catalog construction must not instantiate off-screen views or their models.
- **Load the canvas from the settled viewport.** Keep at most six automatic screen trees live. Unload departed previews immediately. Defer replacements until viewport movement settles. A manually requested preview replaces that set with one tree. Presenting the focused inspector suspends the canvas set. Guard: `FlyoverCanvasViewTests`.
- **Open the canvas fitted to its first group's width.** Reserve whole-graph framing for the explicit Fit All action.
- **Cap automatic graph-depth stacks at the stylesheet row limit.** Spill overflow right inside one labeled depth band while preserving explicit `FlyoverPosition` values exactly.
- **Invoke variant builders through the serial deferred load coordinator.** Never invoke them synchronously from a SwiftUI `body`. Cancelled queued requests must finish without waiting for the active operation or releasing its slot. Guard: `FlyoverContentLoadCoordinatorTests`.
- **Canvas preview readiness is the latest nonempty visible-load expectation.** Variant or generation changes supersede stale completions. Cancelled waiters must resume. `FlyoverSnapshotTests` awaits it before full-content measurement.
- **Keep global traits session-only.** Apply them to registered content, not Flyover chrome.
- **Apply device layout traits to device-sized previews.** Phone orientation selects compact/regular or compact/compact; tablet uses regular/regular. Fixed components inherit host layout traits. Guard: `FlyoverModelTests.devicePreviewsApplyTheirOwnLayoutTraits`.
- **Register forward push/modal routes only.** Flyover derives Back/Dismiss cues from incoming routes.
- **Render connectors as vector views.** A graph-sized Canvas texture can exceed the GPU dimension limit. Source: [`FlyoverConnector`](Sources/FlyoverConnector.swift).
- **Type erase only at the heterogeneous content/control registry boundary.**
- **Validate every stable screen and variant identifier before capture.** Use generated ordinals for image paths.
- **Reject non-finite or non-positive fixed viewport dimensions before capture.** Guard: `FlyoverWebExporterTests`.
- **Serve only a private copy of a validated generated artifact through Astro.** Follow the [shared Astro preview defaults](../../../Tools/README.md#astro-development-previews). Reject replacement links and special files without blocking (`test_flyover_artifact_access.py`, `test_flyover_site.py`).
- Keep dispatch in `Tools/Flyover/flyover_cli.py`, export composition in `Tools/Flyover/flyover_export.py` and recovery in `Tools/Flyover/flyover_publication.py`. Both npm and the launcher use `Tools/Flyover/flyover_preview.py`. A viewer must work without the recorder or an app registration. [Import checks](../../../Tools/README.md#python-imports-under-tools-and-apple) enforce that boundary.
- **Use the repository's shared npm lockfile and Astro launcher.** Keep capture and publication policy outside the web project. Preserve relative hosted asset paths; direct `file://` viewing is unsupported.
- Register hosted export adapters in `.github/flyover-apps.json`. Keep CI capture serial and unsigned. Each app’s ZIP carries only its validated manifest, images and thumbnails. The shared Pages build adds the viewer.
- **Load a thumbnail for every visible web screen.** Select its size from the displayed preview and device pixel density. Reserve full-resolution captures for the inspector and raw PNG link.
- Export profile viewport dimensions from the native capture configuration. Keep schema-1 fallback sizes limited to legacy web artifacts.
- **Apply web residency limits only to offscreen preload candidates.**
- **Restore all web state selections from the URL and clear transient panels on history navigation.**
- **Give the active image scroll area keyboard focus and exempt its arrow keys from screen navigation.**
- **Preserve snapshot-backed capture intent.** Reject mixed sizing matrices unless the app supplies an explicit export policy.
- **Fail full-content export when sizing does not converge.** Never publish a viewport fallback.

## Testing

Swift Testing in [`Tests/`](Tests) covers catalog validation, graph layout, and session state. Rendering is pinned in [`SnapshotTests/`](SnapshotTests) through the module's `FlyoverSnapshotTests` target in the shared `StuffSnapshotTests` scheme.
