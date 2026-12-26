---
name: building-ui
description: Build or review Stuff's SwiftUI/UIKit views, styles, previews, and snapshots using repository conventions.
---

# Building UI

Repository UI contracts take precedence over generic SwiftUI advice.
Use `swiftui-pro` when a task needs additional API, performance, or platform guidance.

## Repository boundaries

- Core/services own domain behavior and side effects; observable models own lifecycle and intents; views render and route intents.
- Extend the production presentation component for in-app examples and theme previews. Keep screen registration and rendering declarations beside the screen.
- Expose derived bindings as model get/set properties. Do not construct `Binding(get:set:)` in views.
- Previews and tests use protocol fakes or production-shaped fixtures, not DEBUG state or parallel refresh paths in product code.
- Presentation work follows visibility. Key tasks by identity-relevant inputs; cancelled work must not publish late state, durable changes, or haptics.

## State ownership and interrupted transitions

- Give each editable value one owner. Pass read-only inputs directly and use `@Binding` when a child edits the parent's value. Pass an observable model through unchanged and use `@Bindable` where a control needs a binding.
- SwiftUI can retain the first `@State` seed while the parent supplies new inputs. Derive live selection and navigation from the owner. Seed local state only when it has an independent lifetime, such as a draft. Decide when that draft resets.
- If an edit must survive dismissal, submit it to its owner when the user acts. The view can disappear before an `onChange` observer sees the edit.
- Keep input available during transitions where possible. When it must wait, name the event that makes interaction safe, such as a measured viewport or SwiftUI animation completion. Handle cancellation, disappearance and replacement explicitly. Ignore callbacks from earlier openings of the same item.
- Never infer UI readiness from elapsed time, `Task.yield()` or dispatching to the main queue again. Use durations for intentional behavior, such as how long a highlight stays visible. If a screen requires both a minimum display time and animation completion, track each condition separately.
- Do not add a watchdog timer to force a transition to finish. A timeout cannot distinguish slow progress from a missing callback. Trace a reachable path where progress stops. If the view waits for an impossible condition, correct the condition. If an interruption skips completion, handle that interruption directly.

When changing these behaviors, use the [mounted view and interruption checks](../../../.agents/skills/code-review/references/repository-checks.md#mounted-views-and-interrupted-transitions) to choose regression coverage.

## SwiftUI view extraction

When adding or changing a child view, count the nonblank, non-comment lines
inside its formatted body, including modifiers and branches. Apply the same
count to inline child views and helpers that return `some View`.

- At 5–19 lines, extract a named `View` type in the parent's Swift file.
- At 20 or more lines, put the named `View` type in its own Swift file.

For a button, measure the whole control, including its action or intent, label,
hit area, styling, disabled state, and accessibility modifiers. If a named
view already represents that button, move it intact when its body reaches
20 lines. [Region picker example](../../../Apple/Apps/Where/WhereUI/Sources/Regions/RegionPickerRegionRow.swift)

## Required task references

Read only the references for the affected behavior, including review work.

| Task | Required reference |
| --- | --- |
| Authored appearance, stylesheets, or subtle card outlines | [Broadway](references/broadway.md) |
| Liquid Glass | [Glass](references/glass.md) |
| Adaptive layout | [Layout](references/layout.md) |
| Accessibility or localization | [Accessibility](references/accessibility.md) |
| UIKit bridges | [UIKit](references/uikit.md) |
| Previews or image coverage | [Previews](references/previews.md) |

Module instructions own product-specific theme and coverage rules. For Where, use the [shared presentation contracts](../../../Apple/Apps/Where/WhereUI/Sources/Shared/AGENTS.md).
