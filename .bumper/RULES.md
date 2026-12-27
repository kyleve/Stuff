# Where Architecture Rules

[`BumperBowling.swift`](../BumperBowling.swift) selects the source and test roots for these checks. The Where architecture rules scan production sources. The Periscope authoring rules also scan affected test targets.

## Boolean enum decisions

[`swift.boolean_case_fallback`](Sources/EnumDecisionRules.swift) catches a subset of the [Swift enum convention](../.agents/references/swift-conventions.md#types-state-and-api-design) in the configured `Sources/` directories.
It flags a single `if case` or `guard case` matching an implicit member without binding a payload when the branch only yields or returns a Boolean literal.
For example, `if case .failed(.reportUnavailable) = state { return true }` silently assigns a fallback to new failures. Switch over the outer state and each relevant failure reason.

The [mutation tests](Tests/EnumDecisionRulesTests.swift) exercise nested patterns and event payload extraction.
SwiftSyntax cannot resolve types here. Use equality for a non-enum constant such as `.zero`.
Equality checks, qualified cases, compound conditions, payload bindings and more complex branches still need review.

## Direct imports

Each target declares the modules it imports within the build graph. CircleCI
runs Tuist's implicit dependency inspection. Tuist treats the local package
as external, so `./lint architecture` and the Repository tools job also
[check Swift imports](../Tools/Architecture/direct_imports.py) against each
owning target's direct dependencies. The [mutation test](../Tools/Architecture/Tests/test_direct_imports.py) covers a shared source whose second owner can only reach a module transitively.
This check considers all conditional branches together. It recognizes repository
modules and external products named by at least one dependency. It cannot identify
an external module absent from every declaration or named differently from its product.

## Classified Periscope events

Repository scopes use `@LogScope`. Their direct nested event structs use `@LogEvent`, and `@LogField` appears only in those event structs.

The rules reject manual `LogEvent` and `LogScopeDefinition` conformances. They also reject the removed remote-field API names.

Macro expansion strings are ordinary test data, not source declarations. The typed syntax rules inspect declarations and identifiers, so they need no path exceptions for macro tests.

Repair a violation with the macro authoring API. Do not add a file exception. Mutation tests in `PeriscopeAuthoringRulesTests` cover each rule.

## Layer boundaries

| Component | Allowed Where dependencies | Framework capabilities |
| --- | --- | --- |
| `InstallerKit` | none (PeriscopeCore for logs) | Foundation, Observation |
| `InstallerKitUI` | none (InstallerKit for updates) | Foundation, SwiftUI, UIKit |
| `RegionKit` | none | Foundation |
| `WhereCore` | `RegionKit` | Foundation, persistence |
| `WherePresentation` | `RegionKit`, `WhereCore` | Foundation, SwiftUI, UIKit |
| `WhereWidgetUI` | `RegionKit`, `WhereCore`, `WherePresentation` | Foundation, SwiftUI, UIKit |
| `WhereUI` | `RegionKit`, `WhereCore`, `WherePresentation`, `WhereWidgetUI` | Foundation, SwiftUI, UIKit |
| `WhereIntents` | `RegionKit`, `WhereCore`, `WherePresentation`, `WhereUI` | Foundation, SwiftUI, UIKit |
| `Where` app | `RegionKit`, `WhereCore`, `WhereUI`, `WhereIntents` | Foundation, SwiftUI, UIKit |
| `WhereWidgets` | `RegionKit`, `WhereCore`, `WhereWidgetUI` | Foundation, SwiftUI, UIKit |
| `WhereShareExtension` | `WhereCore`, `WherePresentation` | Foundation, SwiftUI, UIKit |
| `RegionViewer` | `RegionKit`, `WhereCore`, `WhereUI` | Foundation, SwiftUI, UIKit |

An import of a declared Where module outside these edges is a
`component_boundary` error. An import of a known framework capability outside
the component's allow-list is a `forbidden_import` error. RegionKit and
WhereIntents also forbid `CoreLocation` explicitly: geometry stays below GPS,
and intents use the injected idle-location service rather than starting GPS.

Repair a violation by moving the behavior to its owning layer and exposing the
smallest required value or intent across the existing dependency edge. Do not
expand the allow-list merely to make a new import pass.

Delete or reshape a boundary only when the corresponding module architecture
changes in its `AGENTS.md`, `Package.swift`, or `Apps/Project.swift`; update the
documentation and executable rule in the same change.

## Graph integrity

- `duplicate_ownership` rejects equal or nested source paths owned by two components.
- Configuration validation rejects duplicate module ownership before rule evaluation.
- `declared_dependency_cycle` keeps the Where layer graph acyclic.

`WhereArchitectureTests` mutates the real project configuration and retains its rule settings.
It adds equal/nested RegionKit paths to WhereCore, duplicates RegionKit's module, and adds a RegionKit → WhereCore dependency.
The unchanged graph must pass. Rule violations must have the expected ID and error severity.
Duplicate modules must produce the expected configuration error.

InstallerKit is a shared foundation component. WhereCore, WhereUI, and the app
may depend on it. InstallerKit cannot import Where modules or UI frameworks.
`InstallerKit rejects app and UI dependencies` guards this boundary.
InstallerKitUI renders the shared update screen above InstallerKit. It cannot import Where modules.
WhereUI may depend on InstallerKitUI. The `InstallerKitUI can use the engine but rejects host dependencies` mutation test guards this seam.

The mutation tests in `.bumper/Tests` prove that a valid downward import passes
and that representative upward/framework imports fail with the expected rule.

## Canonical production store opening

`where.production_store_opening` permits `SwiftDataStore.make` only in
`WhereLaunch` (the app process) and `ShareEvidenceModel` (the short-lived share
process). This protects the documented create-once/inject-down rule and prevents
a feature, intent, widget, or view model from independently opening the
production store. Tests and previews use `inMemory()` and are outside the
production scan.

Repair a violation by accepting the existing `WhereStore`/`WhereServices`
through injection. Add another owner only when a genuinely separate process is
introduced and its module documentation names that composition root. Delete the
rule if production store construction becomes compiler-enforced by the API.

## Compatibility transport ownership

`where.compatibility_transport_ownership` confines production construction of `CloudKitDataCompatibilityTransport` to [`RegularApplicationRuntime`](../Apple/Apps/Where/App/Sources/RegularApplicationRuntime.swift).
Inject its coordinator into consumers. The mutation test accepts runtime construction and rejects a competing UI owner with error severity.
This rule checks construction ownership, not runtime admission or shutdown ordering. `WhereCompatibilityModelTests` and Core compatibility tests cover those decisions.
Remove the rule if the type system enforces construction ownership.

## Checked concurrency boundaries

`where.checked_concurrency_boundaries` rejects `@preconcurrency` throughout
production code and confines `nonisolated(unsafe)` to the five existing,
documented task-lifecycle owners. Those owners use the escape hatch only so
nonisolated `deinit` can cancel an otherwise actor-confined observation task.

Repair a violation with checked isolation. If an escape hatch is unavoidable,
first document why its synchronization is sound on the owning declaration;
then update the narrow path set and mutation tests together. Delete the rule if
Swift gains a checked language mechanism for this deinit/task-lifetime pattern.

This rule follows the typed-query pattern proven by TheButtonHeist's
`buttonheist.checked_concurrency` rule. That existing lower-level rule was
audited and retained: Where needs the same check plus explicit exceptions for
its documented observation-task lifecycle.

## Reserved-region layout ownership

`where.reserved_region_layout_ownership` permits `reservedRegions` calls only in `AdaptivePaneGeometry` within WhereUI.
Views use that adapter or `AdaptivePaneContainer`. Keep the system margins and physical coordinate mapping there.
The syntax guard checks member-call spelling; it does not resolve aliases or function references.
`WhereProjectRulesTests` covers direct member-call mutations.

## Composition ownership

`where.services_composition_ownership` keeps direct `WhereServices` construction and
`WhereServices.forTesting` inside WhereCore and WhereUI's `PreviewSupport` in production source
directories. Tests can use the factory. Other Where consumers receive the assembled services.
The syntax rule recognizes the type name, its module-qualified spelling and implicit
`.forTesting(store:locationSource:…)` through its first two argument labels. A binding or direct
return with an explicit type can disambiguate another factory with those labels. A `Self`
receiver or result uses its nearest enclosing type or extension. Nested calls
with inferred receivers rely on the labels. The rule cannot resolve type aliases or function
references. `WhereProjectRulesTests` exercises those call spellings,
the allowed paths, injection and unrelated factories.

`where.live_location_source_ownership` permits `CoreLocationSource`
construction only in `InstallationLocation`. This makes the "intents never start GPS"
contract executable and keeps the live location source at the app process
composition root.

Repair either violation by accepting the existing dependency through an
initializer or the established launch hook. Change the allowed scope only when
the corresponding composition design changes in `Apple/Apps/Where/AGENTS.md`. Delete the
rules if every guarded construction path becomes inaccessible outside its owner at compile time.

The live location source uses Bumper's standard `constructionOwnership` shaper. TheButtonHeist's
`buttonheist.semantic_observation_commit_ownership` boundary rule was audited
as the analogous lower-level ownership check and retained. The service rule also matches the
test factory’s member-call syntax.

## Gregorian calendar

`where.gregorian_calendar` rejects explicitly spelled `Calendar.current` in
Where's production sources. It does not catch an implicit `.current` whose
contextual type is `Calendar`. The enforcement gap and missing mutation test
are tracked in the root [Repo backlog](https://linear.app/kve/view/df229f7aa2f4).
Day and year math still requires an injected Gregorian calendar or,
inside WhereIntents, `Calendar.whereIntents`.

The architecture DSL and standard shapers cannot distinguish two static
members of the same Foundation type, so this uses a typed
`MemberAccessExprSyntax` query. TheButtonHeist's
`buttonheist.demo_accessibility_identifier` member-reference rule was audited
and retained as the closest lower-level pattern.

## Store transaction boundary

`where.store_transaction_boundary` requires calls to the mutating `WhereStore`
surface through `store` or `self.store` to be lexically contained by
`store.perform { ... }` or `store.performInCurrentGeneration { ... }`.
Attribution revisions use this same boundary; their coordinator also requires
the reviewed data generation and reassesses before writing.
Guard: `sample attribution revisions require a guarded transaction`.

The checked methods are `add`, `write`, `setManualDay`, `clearManualDay`,
`clear`, `clearAll`, `setIssueDismissed`, `restoreDismissedIssue`,
`setTrackedRegion`, `setPrimaryRegions`, and `addSampleAttributionRevision`.

## App Shortcuts provider ownership

`where.app_shortcuts_provider_ownership` allows `AppShortcutsProvider`
conformance only in the [Where app component](../Apple/Apps/Where/App/Sources/WhereShortcuts.swift).

## Logging facade

`where.logging_facade` rejects direct `OSLog` imports and `print(...)` calls in
Where production sources. Production logging uses the typed `WhereLog` or
`RegionLog` Periscope facades.

This complements `where.logging_type_ownership`, which controls where the
typed event declarations live.

## Preview coverage

`where.preview_coverage` requires every WhereUI, WhereWidgetUI, or WhereWidgets source file
that declares a `View`, `Widget`, or `WidgetBundle` struct to contain at least
one `#Preview`.

## Transitive Broadway ownership

WhereIntents and WhereWidgets explicitly forbid direct `BroadwayCore` and
`BroadwayUI` imports through the built-in `forbidden_import` rule.

## Logging vocabulary ownership

`where.logging_type_ownership` keeps every nominal type ending in `Log` under a
module's `Sources/Logging` directory, including [the app's logging directory](../Apple/Apps/Where/App/Sources/Logging). This preserves the existing convention
that collaborators and their typed Periscope event vocabulary do not accrete in
the same files.

Repair a violation by moving the logging type into the owning module's Logging
directory. Delete or reshape the rule if the repository deliberately adopts a
different logging vocabulary layout. Bumper's standard
`singleNominalSpelling` shaper expresses the invariant; no custom syntax rule
is needed.
