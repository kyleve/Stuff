# StuffTestHost – Module Shape

StuffTestHost is the **iOS test host app** for hosted Swift Testing bundles. It is a UIKit-only `.app` target in [`Apps/Project.swift`](../../Apps/Project.swift), not a library. Every `unitTests(...)` bundle depends on it so Xcode injects the host at test time. See [`README.md`](README.md) for scope.

Read the root [`AGENTS.md`](../../AGENTS.md) first. That file owns build system, formatting, and global conventions.

## Scope & invariants

- **Use UIKit only.** Do not add feature UI, a SwiftUI entry point, or test assertions in production sources.
- **Provide a key window with a root VC.** Hosted tests assume `TestHostSupport.hostKeyWindow()` returns a window whose `rootViewController` is non-nil. Do not defer window creation. Do not leave root unset.
- **Stamp the window in `SceneDelegate`.** Set `isMainTestHostWindow` in `scene(_:willConnectTo:)`. `TestHostSupport.hostKeyWindow()` finds the host window only by that marker, not by "the first key window".
- **Keep the scene name aligned with the plist.** `AppDelegate` must modify and return the session's plist-derived configuration. Do not construct a separately named configuration that can drift from `Apps/Project.swift`.
- **Keep the test root's native bars horizontal.** Virtual phone and tablet snapshots must not inherit Duo's side bar. Validate native Duo bars in the production app.

## Don't add products here for `Bundle.module`

The host depends on `TestHostSupport` and nothing else. It embeds no resource bundles.

Tuist generates the resource accessors for the libraries a test bundle links.
Resolve a missing resource at its owning library or bundle. Follow the [double-linking rule](../../.agents/references/targets.md#never-double-link-a-product-whereui-already-carries) when adding test dependencies.

## Testing

The host has no test target. `StuffTestHostSmokeTests` (in `LifecycleKitTests`) and every `TestHostSupport.show` call site cover its invariants.
