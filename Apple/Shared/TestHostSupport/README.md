# TestHostSupport

UIKit hosting and run-loop helpers for the hosted Swift Testing bundles that run inside [`StuffTestHost`](../StuffTestHost).
It is the single, dependency-free home for the helpers that used to be duplicated across `WhereTesting` and `BroadwayTesting`.

## Install

Library product in the root [`Package.swift`](../../../Package.swift) (`Apple/Shared/TestHostSupport/Sources`).
It is **test-only**.
Hosted test bundles depend on it (via the `unitTests` helper in [`Tests/Project.swift`](../../../Tests/Project.swift)).
The `StuffTestHost` app also links it so its `SceneDelegate` can mark the host window.
Never link it from a shipping app target.

```swift
import TestHostSupport
```

## Quick start

```swift
import Testing
import TestHostSupport

@MainActor
@Test func rendersContent() async throws {
    let vc = MyViewController()
    try await show(vc) { vc in
        await vc.loadContent()
        #expect(vc.titleLabel.text == "Hello")
    }
}
```

## Public API

- `hostedAccessibilityObjects(in:)` walks native and virtual accessibility elements. `activateHostedButton(_:in:matching:)` waits for and activates a visible button. `waitForHostedState(_:in:until:)` names a stalled interaction and reports its mounted labels. Link and import `AccessibilitySnapshotParser` in test bundles that exercise SwiftUI accessibility on a fresh simulator.

- `show(_:loadAndPlaceView:timeout:perform:)` — hosts a `UIViewController` in the test host's main window for the duration of `perform`, driving the real UIKit appearance lifecycle (`addChild` → attach → `didMove(toParent:)`, reversed on teardown) and restoring `layer.speed` even if the body throws. Synchronous and async-body overloads keep the view hosted while their body runs.
- `hostKeyWindow()` — the host's designated window (see below), or `nil` before the scene connects.
- `waitFor(timeout:predicate:)` — pump the run loop until a predicate holds.
- `waitForAsync(timeout:predicate:)` — suspend between predicate checks so main-actor tasks can run. Uses a monotonic deadline and propagates cancellation.
- `UIWindow.isMainTestHostWindow` — the marker the host stamps on its window.

## How it works

`StuffTestHost`'s `SceneDelegate` creates one window, gives it a root view controller, and sets `window.isMainTestHostWindow = true`.
`hostKeyWindow()` selects *that* window rather than "any key window".
A stray system window (keyboard, text-effects) or a window a test created can never stand in for it.

`show()` waits (pumping the run loop) for the host window and its root view controller to exist before hosting.
A test that runs before the host scene has connected does not spuriously fail.

## Contracts & limitations

- **The marker is an associated object keyed on a name-interned `Selector`.** This module is a static library embedded into every image that links it (the host app and each `.xctest` bundle).
  The key must resolve to the same pointer in every image.
  A per-image `static var key` would not.
  See the doc comment on `isMainTestHostWindow`.
- **Main-actor only.** All entry points are `@MainActor`.
  Call them from `@MainActor` test suites.
- **No assertions.** These are hosting/timing helpers, not a testing framework.
  They `throw` on timeout so a test fails loudly rather than hanging.
