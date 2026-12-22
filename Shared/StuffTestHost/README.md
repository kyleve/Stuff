# StuffTestHost

A minimal UIKit iOS app that **hosts** Swift Testing unit-test bundles.
Hosted tests run in a real process with a key window and root view controller.
`TestHostSupport.show(_:perform:)` can drive UIKit appearance lifecycle and SwiftUI `onAppear` in tests.

The host does almost nothing: blank root view, no business logic.
Feature code under test lives in SPM libraries.
Test bundles link those libraries plus `TestHostSupport` and run inside this app (see [`Tests/Project.swift`](../../Tests/Project.swift)).

## What it provides

- `@main` [`AppDelegate`](Sources/AppDelegate.swift) — installs the scene delegate on the plist-derived default window-scene configuration.
- [`SceneDelegate`](Sources/SceneDelegate.swift) creates the key window and marks it `isMainTestHostWindow` so `hostKeyWindow()` can find it.

The empty root controller uses horizontal native bars. This keeps virtual phone and tablet frames free of the Duo simulator's side bar.
Synthetic Duo viewports cover bounds, content, and layout policy. They do not reproduce the simulator's physical pose or native vertical bars.
Native bar and folding validation uses the production app in Device Hub and on hardware.

## Bundle.module and resources

Tuist generates resource accessors for the libraries linked by each test bundle.
`Bundle.module` resolves RegionKit’s geometry from `RegionKit.framework`.

## Testing the host

Host invariants (key window + root view controller) are asserted by [`StuffTestHostSmokeTests`](../../Apple/Shared/LifecycleKit/Tests/StuffTestHostSmokeTests.swift) in `LifecycleKitTests`.
Individual feature bundles rely on `TestHostSupport.show` for deeper lifecycle coverage.
