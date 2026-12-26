# 03 — Lockout presentation and runtime lifecycle

- Status: complete
- Depends on: [01 · Unified access](01-unified-access.md) and [02 · Widget access](02-widget-access.md).
- [Overview](README.md) · US-02 and US-03, R-07–R-09, X-01–X-05

## Summary

A window may still show incompatible history while Where closes the store, and location updates can arrive without any window open.

1. **Hide history immediately behind one recovery screen.** The same screen handles launch and a running session.
2. **Coordinate location and foreground work across windows.** One inactive window cannot suspend work another still needs.

## Two events that can outlive a window

An account can become incompatible while the map is still on screen. Where must hide that history immediately, even if an earlier store open or GPS operation takes time to finish. The same recovery screen should work when the app starts in that state.

There is a second timing problem. iOS can wake Where for location delivery before any window exists. A window can also go inactive while another is still visible. Tying process work to one root view would make both cases harder to handle.

## One screen can cover every phase of launch

Before this step, `RootView` could draw the lockout in three places. The outer check already covered launch, waiting and the running session. Keeping it there lets Where replace the whole history view as soon as access fails. Even if verification succeeds quickly, the [monitor](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift) keeps a stale active scope hidden until retirement releases it.

The compatibility gate still has a job. It pauses launch until the monitor can complete it. LifecycleKitUI treats an unregistered gate as a terminal error, so removing the gate view altogether would break recovery. The registered view shows the launch splash for the brief interval before launch continues. Only [RootView](../../Where/WhereUI/Sources/RootView.swift) presents the lockout.

The name `release()` hid how much work cleanup could involve. We renamed it `shutdown()` on [WhereStartupState](../../Where/WhereUI/Sources/Model/WhereStartupState.swift). [WhereModel](../../Where/WhereUI/Sources/Model/WhereModel.swift) still stops recording first, drains work that can retain the store and finally releases the installation’s location resource. History, consent and queued locations survive lockout.

## Which window owns foreground work?

The [app-level scene phase](https://developer.apple.com/documentation/swiftui/scenephase) stays active while any scene is active. That makes it a useful signal for polling once per process. An individual scene still knows when its own splash first becomes visible. Keeping both signals preserves the minimum visible splash after a launch that began in the background.

At the November 17 review against `ee67c64d7`, the team kept [scene activity](https://developer.apple.com/documentation/uikit/managing-your-app-s-life-cycle) separate from process launch. The existing runner owns its background work. The regular runtime owns a cancellable task for the additional work needed while a scene is active.

| Event | What happens |
| --- | --- |
| Process launch, including a location wake | `didFinishLaunching` prepares the installation and starts the runner without needing a view. |
| First active scene | Start foreground polling. Promote the runner so the splash can appear during the wait. Refresh compatibility and activate the current session only if it is still safe. |
| Another active callback | Keep the existing work. One inactive window cannot stop polling while another is active. |
| No active scene | Stop polling and cancel pending activation. The runner can continue legitimate background work. |

A cancellation request can arrive before the activation task starts or while promotion or verification is suspended. The runtime checks cancellation and activity before starting and after each wait. It also checks whether the monitor is blocking before calling the session. A late successful refresh therefore cannot activate an obsolete foreground request.

The Inspector runtime had no regular app work to perform. InstallerKit kept its visible update UI. The compatibility monitor kept the widget callback from step 02. No change to cloud publication eligibility or the first-reveal state machine was needed.

## What changed after the merge

The gate registration moved into [WhereSessionLaunch](../../Where/WhereUI/Sources/WhereSessionLaunch.swift) when the launch views were split in `70d6f0350`. The root still owns the single lockout.

[PR #495](https://github.com/kyleve/Stuff/pull/495) forwarded only whether the app was active. By `e7f6b738b`, [regional arrivals](https://github.com/kyleve/Stuff/pull/624) also needed to distinguish inactive from background. [WhereApp](../../Where/Where/Sources/WhereApp.swift) now forwards the initial and subsequent phases through `scenePhaseChanged(_:)`. [RegularApplicationRuntime](../../Where/Where/Sources/RegularApplicationRuntime.swift) updates arrival activity first, then uses the same active transition check for polling and session work.

The [lockout view](../../Where/WhereUI/Sources/Compatibility/DataCompatibilityView.swift) also gained two recovery aids.

- [App Updates](https://github.com/kyleve/Stuff/pull/565) lets someone who needs a newer build browse updates without opening history. The button requires an update model and is hidden in demo. A [presentation regression](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift) opens the sheet while the store stays closed.
- [Version explanations](https://github.com/kyleve/Stuff/pull/566) let a newer recorder publish localized reasons in the optional `changeReason` field. A reader that supports explanations can keep the reason with the highest known version and show it again offline. If no usable translation is available, the ordinary update message still works.

The [process model](../../Where/WhereUI/Sources/Model/WhereModel.swift) still owns onboarding work and exposes the current session. A session-only model was explicitly left to [STU-335](https://linear.app/kve/issue/STU-335).

## Verification

The reviewed plan was `3c75833d6`. Removing runner startup from the production root exposed a fixture dependency. Interactive DEBUG previews do not run the readiness hook used only during image capture. Independent review caught this. Both logged-in fixtures and the onboarding preview now start their own runners. The reviewer rechecked the callers, gate registration, cancellation, admission and shutdown ordering and found no remaining issue.

The rebuilt selection used

```sh
./test --only WhereTests/WhereRuntimeActivityTests \
  --only WhereTests/WhereAppTests \
  --only WhereUITests/WhereCompatibilityModelTests \
  --only WhereUITests/WhereModelTests \
  --only WhereUITests/WhereLaunchTests \
  --only LifecycleKitUITests \
  --only WhereUISnapshotTests/RootViewSnapshotTests \
  --only WhereUISnapshotTests/DataCompatibilityViewSnapshotTests \
  --no-generate --record never --review --timings
```

| Historical check | Result |
| --- | --- |
| Unit tests | 83 passed. The six new [runtime cases](../../Where/Where/Tests/WhereRuntimeActivityTests.swift) covered headless inactivity, cancellation before starting, duplicate activation, verification finishing after inactivity, incompatible refresh and stopping the poll. |
| Root and lockout images | 20 references and 36 captures passed. Sixteen theme sheets differed in bytes with zero changed pixels. References stayed unchanged. |
| [FirstForegroundReveal](../../Where/Specifications/FirstForegroundReveal/README.md) | `./tla-check FirstForegroundReveal` with pinned Temurin matched all eight expected outcomes in `.build/tla/runs/FirstForegroundReveal.kb06UZ`. State counts were unchanged for both current configurations and the negative and reachability cases. Only the mapping to source moved. |
| Repository checks | `./ide --no-open`, SwiftFormat, SF Symbols, guidance and whitespace passed. The test runner passed 30 architecture rule tests, enforcement and host helper regressions. |

Reviewers inspected all four root images and representative iPad light and iPhone AX5 lockout sheets. The ready screen, warning badge, rosettes and large text remained intact. Those historical captures predate the recovery additions above. They cannot establish interaction, VoiceOver, motion, real background delivery or scheduling across windows.

## Outcome

[Implementation `e908eef36`](https://github.com/kyleve/Stuff/commit/e908eef364c07875c963fd5065aa708465dba182) completed the series. The team published replies on [shutdown naming](https://github.com/kyleve/Stuff/pull/495#discussion_r4606530707), [one lockout](https://github.com/kyleve/Stuff/pull/495#discussion_r4606532427) and [runtime ownership](https://github.com/kyleve/Stuff/pull/495#discussion_r4606534388). It refreshed the root and lockout image comments, PR description and STU-334 record. The [overview](README.md#plan-review-and-delivery) records the later integration run and merge. No implementation remains here.
