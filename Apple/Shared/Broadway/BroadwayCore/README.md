# BroadwayCore

Foundation types for the Broadway design system.
`BroadwayCore` defines the `BContext` environment that flows through a view hierarchy.
It carries the current traits, themes, and a lazily-populated stylesheet cache.

## Public API

- **`BContext`** — root environment container (`baseTraits` + `traitOverrides` → `traits`, plus `themes`). `Equatable` + `Sendable`. `stylesheet(_:fallback:)` resolves a stylesheet inline (no `try`), trapping in debug and returning the fallback in release on a programmer error.
- **`BTraits` / `BThemes`** — type-keyed containers for trait and theme values. `BTraits.Overrides` layers scoped overrides over base traits.
- **`BStylesheets`** — a resolver for a snapshot of the merged traits and themes. `get(_:)` creates sheets lazily and throws `StylesheetError` for dependency cycles or failed initialization.
- **`BAccessibility`** — accessibility snapshot (`.current()`) + observation: a `UIViewController`-based `BTraitsValue` observer, plus a view-controller-free `.changes()` `AsyncStream` a SwiftUI root can consume from a `.task`.
- **Utilities** — `CopyOnWrite`, `EquatableIgnored`, `StylesheetError`.

`BScaledDimension.value(_:relativeTo:category:)` scales authored geometry with
system font metrics and an explicit Broadway content-size category. Use it during
stylesheet slicing. `BContentSizeCategory.uiContentSizeCategory` provides the
reverse of `BContentSizeCategory.from(_:)` for UIKit consumers.

`BModeVarying<Value>` stores light and dark values without reading ambient traits.
Its read-only subscript selects a value from an explicit `BMode` during slicing.
It conditionally conforms to `Equatable`, `Hashable`, and `Sendable` when its value does.

```swift
let opacity = BModeVarying(light: 0.14, dark: 0.3)
let resolvedOpacity = opacity[context.traits.mode]
```

`BHorizontalSizeClass` and `BVerticalSizeClass` expose only compact and regular values.
Both default to compact. Their UIKit initializers map unspecified and unknown values to compact, so styling consumers need only two cases.
`BTraits.system` registers both for live UIKit observation. Scoped overrides use the matching properties on `BTraits.Overrides`.

## Stylesheet resolution

Each new `BContext` owns a cache. Copies share it and keep their own inputs. UIKit propagates the context through a custom trait on `UITraitCollection`.
Reading `context.stylesheets` captures the current merged traits and themes. Read it again after changing inputs to select the new key.
Returning to a previous key reuses its sheet. Entries live as long as the cache, and equality ignores the cache.

### Actor isolation

UIKit and SwiftUI can pass a `BContext` around as a value. Only the main actor can resolve a stylesheet.
Call `stylesheet(_:fallback:)` or `stylesheets.get(_:)` from the main actor and mark computed SwiftUI
environment properties that resolve a sheet `@MainActor`. Views keep using `@Environment`.

`BStylesheet.init(context:)` runs synchronously on the main actor. Derive the sheet from the read-only
inputs and resolve dependencies through `context.stylesheets`. The cache tracks the keys of nested
initializers to report cycles. Throwing removes the key from that stack and leaves the sheet uncached for retry.

Trait and theme values travel with the context, so `BTraitsValue` and `BTheme` require `Sendable`.
`EquatableIgnored` is sendable only when its wrapped value is sendable.

## Install

Local SPM library declared in the root [`Package.swift`](../../../../Package.swift).
Depend on it with `.package(product: "BroadwayCore")`.
Run tests with `./test BroadwayCoreTests`.

## Presentation identity and repeatable actions

Create a stored `PresentationID<Owner>()` when opening an editor or starting an animation. Keep that ID through updates and pass it to callbacks that finish the run. Reopening the same item gets a fresh ID.

Store an `EventTrigger` when repeating an action should change a SwiftUI feedback, animation, or task key. Call `fire()` at the action and pass the value to the consumer. Observers can coalesce changes between view updates. Use a stream or queue when each occurrence requires delivery.
