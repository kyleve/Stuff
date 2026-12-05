# WhereUI – Module Shape

WhereUI owns Where's presentation and observable models. Read the [feature contract](../AGENTS.md) and [root contract](../../AGENTS.md).
Its [README](README.md) describes the API; the required task references below own local behavior.

## Required task guidance

Read the matching instructions before changing or reviewing that behavior, including its tests and callers outside this directory.

| Task | Required guidance |
| --- | --- |
| Unit tests, image snapshots, test fixtures, or coverage changes | [Test contracts](Tests/AGENTS.md) |
| Settings, feature discovery, icons, updates, backup export, or diagnostic controls | [Settings contracts](Sources/Settings/AGENTS.md) |
| Launch, compatibility, reset, installation sidecars, log retention, or scope models | [Launch and installation-context contracts](Sources/Launch/AGENTS.md) |
| Developer tools, Inspector, demo controls, or Flyover | [Developer and Flyover contracts](Sources/Developer/AGENTS.md) |
| Calendar, Your Year, Timeline, or scene report publication | [Calendar and timeline contracts](Sources/Year/AGENTS.md) |
| GPS correction reviews, flight notices, or point actions | [Flight-review contracts](Sources/Resolution/AGENTS.md) |
| Artwork, styling, themes, shared controls, or motion | [Shared presentation contracts](Sources/Shared/AGENTS.md) |
| Locations, Elsewhere, adaptive panes, card ranking, or estimates | [Locations and adaptive-pane contracts](Sources/Primary/AGENTS.md) |
| Planned stays, forecasts, estimated-time controls, or Home presentation | [Planning presentation contracts](Sources/Forecasting/AGENTS.md) |

## Observable ownership

- Own presentation observables at the smallest stable screen, sheet, or flow that serves their consumers.
  Keep shared projections and drafts in the scene or flow that must preserve them across navigation or layout changes.
- Pass live values down and use `@Binding` for edits. For an observable model, pass the same instance and use `@Bindable` where a control needs a binding.
  A child that seeds `@State` from a changing input can keep the first value indefinitely. Reserve copies for independent state such as an uncommitted draft.
- If a transition hides content or blocks interaction, trace how input and accessibility return when layout, gesture, or animation callbacks never arrive.
  Exercise interruption and make sure a late completion cannot change a newer presentation.
- Use [`ObservableHostingView`](Sources/Shared/ObservableHostingView.swift) when a view-owned model should be created only after its destination mounts.
  Give the host a new identity when a different input needs a fresh model. Use `@State` directly for simple view-local state.
- Drive visibility-sensitive work separately from model lifetime. Cancel obsolete reads and suppress late presentation.
  Keep accepted work that must finish after dismissal with the owning service or coordinator.

## Scope & dependencies

- Use WherePresentation for region styles and evidence labels. WhereUI re-exports
  SFSafeSymbols for its presentation API consumers.
- Composition is the one exception: `WhereScope` and `WhereModel` decide which
  world the app is logged in to and assemble it. That's launch wiring, not
  domain logic — see [Scopes and the launch](../Guidance/launch.md#scopes-and-the-launch).
- Inject app and isolated worlds through `whereEnvironment(_:)`. Derive the app session, demo status, theme, and region styles from one model. Isolated hosts supply their session and clear inherited updates and developer tools. Guard: `WhereEnvironmentTests`.
- WhereIntents gets Broadway through `whereBroadwayRoot()`. WhereWidgets gets
  its root from WhereWidgetUI. Keep Broadway imports inside the presentation
  modules as required by the [adapter boundary](../../.bumper/RULES.md#transitive-broadway-ownership).
