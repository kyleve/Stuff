# BroadwayUI – Module Shape

See [README.md](README.md) for the UIKit/SwiftUI components and BroadwayCore dependency.

Read the root [`AGENTS.md`](../../../../AGENTS.md) and the group [`../AGENTS.md`](../AGENTS.md) first.

## Scope & invariants

- **Keep shared components here only.** Put app-specific views in BroadwayCatalog.
- **Defer `BRootViewController` setup** until the controller enters a valid hierarchy (`viewIsAppearing`). Before then, `context` is `nil`.
- **The controller publishes context to descendants through `traitOverrides.bContext`.**
- **Do not add `BTraitsObserver` to `BRootView`.** SwiftUI re-evaluates `body` on color-scheme, Dynamic Type, and size-class changes.
- **A `.task` mirrors `BAccessibility.changes()` into state.** Both rebuild the injected `BContext`.
- **Context-building lives in `BRootContext.make(...)`.** That makes the trait mapping testable without a host.
- **Map unavailable SwiftUI size classes to compact on both axes.** Keep this consistent with BroadwayCore's UIKit mapping.
- `BContext+SwiftUI` must read `\.bContext` synchronously from its pure-SwiftUI `EnvironmentKey` when set by `BRootView`, `broadwayRoot`, or `bTraitOverrides`. Do not round-trip through `UITraitCollection` or accept first-frame lag.
- Mirror that value into UIKit traits for nested UIKit views. When no SwiftUI value is set, fall back to the UIKit trait-bridged value so `BRootViewController` context still reaches SwiftUI.

## Scroll restoration

- Keep scroll restoration opt-in through an explicit stable scope. Key entries by view type and typed role; a context change replaces the entry, not its value in a historical cache.
- Resolve a mount again only when its scope, key, or context changes. Capture the resolved entry in native observable bindings. Outgoing views and obsolete contexts must not write into a replacement entry. Guard: `BScrollPositionTests`.
- Views own initial positioning and missing-target policy. The shared store must not import application types or synchronize panes.

## Testing

Run `BroadwayUITests` in `StuffTestHost`, linking `TestHostSupport` (`./test BroadwayUITests`).
