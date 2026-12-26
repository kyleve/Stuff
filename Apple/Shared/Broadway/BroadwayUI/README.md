# BroadwayUI

UIKit + SwiftUI components that carry a `BContext` (from BroadwayCore) through the view hierarchy.

## Public API

- **`BRootViewController`** — a container view controller that owns the root `BContext`, observes system trait changes via `BTraitsObserver`, and republishes the context to descendants through `traitOverrides`. The designated initializer wraps any `UIViewController`. A convenience initializer hosts SwiftUI content directly.
- **`BRootView` / `.broadwayRoot(themes:)`** — the SwiftUI-native root. Seeds a root `BContext` from the live system traits (`@Environment(\.colorScheme)`, `\.dynamicTypeSize`, both size classes, and `BAccessibility.changes()`) plus the given `themes`, and injects it so descendants read `@Environment(\.bContext)`. Unlike the UIKit root it takes `themes`, letting an app seed palette/typography at the root.
- **`BTraitOverridesViewController`** — scopes trait overrides to a subtree while preserving inherited base traits and themes.
- **SwiftUI bridges** — `BContext+SwiftUI` resolves `@Environment(\.bContext)`, preferring a synchronous pure-SwiftUI value (set by `BRootView` / `broadwayRoot` / `bTraitOverrides`, and mirrored into UIKit traits so it also reaches nested UIKit) and falling back to the UIKit trait-bridged value when none is set. Plus `BTraitOverrides+SwiftUI` and the `BMode` / `BContentSizeCategory` initializers from `ColorScheme` / `DynamicTypeSize` (`BTraitValues+SwiftUI`).

## Usage

```swift
let root = BRootViewController {
    ContentView() // SwiftUI content
}
window.rootViewController = root
```

`context` is `nil` until the controller enters a valid hierarchy.
Setup (child creation, trait observation, and the initial context) runs on `viewIsAppearing`.

In a pure-SwiftUI app, wrap the root view instead — no UIKit host required:

```swift
WindowGroup {
    ContentView() // reads @Environment(\.bContext)
        .broadwayRoot(themes: appThemes)
}
```

The root observes horizontal and vertical size classes through SwiftUI.
Missing or unknown size classes resolve to compact on both axes, matching the UIKit bridge.
Later explicit values update the context normally.
`bHorizontalSizeClass(_:)` and `bVerticalSizeClass(_:)` scope Broadway layout policies to a subtree.
These overrides affect stylesheets; native container traits remain under system control.

## Interactive tooltips

Put `.tooltipContainer()` on the stable ancestor whose bounds should contain
the card. It presents one tooltip above its descendants, including a clipped
scroll view. A nested container owns its own presentations. Without a container
the source stays inline and no card appears.

```swift
@State private var target: BTooltipTarget<Item.ID>?

var body: some View {
    NavigationStack {
        Button(item.name) { target = .init(selection: item.id) }
            .tooltip(target: $target) { id in
                ItemInspector(id: id, close: { target = nil })
            }
    }
    .tooltipContainer()
}
```

The short initializer anchors to the entire control. If a scroll view or
another container can clip it, supply a live viewport or dismiss on scroll.
For a grid, attach one source to the grid or viewport. Pass the selected cell's
`rect`, the visible `viewport` and an optional tracking `point` in that source's
local coordinates. Keep those rectangles current during layout and scrolling.
The visible intersection guides the tip. The card can extend past that clip
up to the host's safe bounds. Supply `bounds` to restrict it further, for
example to the pane containing the target.

The card inherits the container's environment. Pass any source-local values
explicitly. Provide a close action, allow long content to scroll within the
proposed size, and wait for `isTooltipPresented` before moving accessible
focus. Outside taps, escape and loss of the source dismiss the active card.
Give each source its own binding. Presenting another source clears the old
one. Changes within a source slide the same presentation.

By default the container resolves the shared `BTooltipStyle` stylesheet from
the Broadway context. It adapts the outline and transitions to accessibility
settings. An app stylesheet can start with `try context.stylesheets.get(BTooltipStyle.self)`,
customize `geometry`, `surface` or `motion`, and pass the result to
`.tooltipContainer(style:)`.

Set `surface.fill` to `.opaque(color)` or `.frosted(tint:opacity:blurScale:)`.
The tint opacity is independent of blur. A scale of 1 keeps the full system
blur, smaller positive values shorten it, and zero leaves only the tint.

## Scroll restoration

`BScrollPosition` exposes a native `ScrollPosition` binding. Add
`.bScrollRestorationScope()` to a stable ancestor to retain positions when its
descendants are replaced. A caller-owned `BScrollRestorationStore` can also be
supplied to the modifier. Without a scope, positions remain local to the view.

Initialize the wrapper with the view type, a typed role, a context token, and the
scroll target ID type. Independent panes need independent roles or scopes.
Changing context (for example, region or year) discards the previous position;
returning to that context starts fresh. Old bindings retain their detached entry
and cannot overwrite its replacement. Stores belong to one scene/session.

Views choose initial anchors, wait for content, and handle missing targets.
Call `_position.initialize(id: target, anchor: .top)` or `.initialize(edge: .top)`
from a view task after content is ready. The first call restores the retained target for this mount,
or applies the initial policy for a new context. Later calls in the same mount are no-ops.
A pending restoration protects the previous target from provisional layout updates. User movement supersedes that pending restoration.

Use `_position.scrollTo(id: target, anchor: .bottom)` or `.scrollTo(edge: .top)` for
explicit commands. These retain alignment, which `ScrollPosition` does not expose
for reading. The native binding still supports immediate scrolling, but commands
through that binding cannot retain non-default alignment. User scrolling adopts
top alignment. The read-only `anchor` property supplies transition geometry.
The wrapper retains the concrete context type until the heterogeneous store boundary.
A context closure can read a live observable input when the owning view updates.
Reading an unmounted wrapper asserts in debug builds; release builds use an isolated
fallback that cannot access or replace a mounted scope entry.
The store neither interprets application data nor synchronizes separate panes.
Use identified content and alignment for restoration; pixel offsets are not a
cross-layout restoration contract. Guards: `BScrollPositionTests`.

## Install

Local SPM library declared in the root [`Package.swift`](../../../../Package.swift) (depends on BroadwayCore): `.package(product: "BroadwayUI")`.
Run tests with `./test BroadwayUITests`.
