# WherePresentation

Shared presentation of Where domain values. Import `WherePresentation` for
`EvidenceKind.displayName` and `EvidenceKind.symbol`. The app and share extension
use the same localized labels and typed SF Symbols.

The app, widgets, and App Intents share `RegionStyleResolver` and
`RegionAppearanceCatalog` for per-region tints, symbols, and emoji. Shared
region day counts and theme titles resolve through this module's catalog.

[`WherePresentationTests`](Tests) covers shared formatting, ranking, and appearance.
