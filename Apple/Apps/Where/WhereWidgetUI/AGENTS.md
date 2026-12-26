# WhereWidgetUI

Read the [repository contract](../../../../AGENTS.md), the [Where contract](../AGENTS.md),
and the [module README](README.md).

- Keep the views extension-safe and render from the published value snapshot.
  App Group access and timeline scheduling belong to WhereWidgets.
- Seed standalone widgets with `whereWidgetRoot`. The app gallery already
  inherits the Broadway context and region appearances from WhereUI.
- Keep previews with the views and image references in the existing
  `WhereUISnapshotTests` bundle. The gallery suite covers the app integration.
- `WhereWidgetRootTests` checks the hosted widget's published theme and region
  appearances.
