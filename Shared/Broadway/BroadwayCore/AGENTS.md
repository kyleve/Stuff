# BroadwayCore – Module Shape

See [README.md](README.md) for the foundation API. Keep BroadwayCore free of app and sibling-module imports.

Read the root [`AGENTS.md`](../../../AGENTS.md) and the group [`../AGENTS.md`](../AGENTS.md) first.

## Scope & invariants

- **Keep the `BStylesheets` lookup key in sync on `BContext`.** Every `didSet` on `baseTraits`, `traitOverrides`, or `themes` must call `updateTraits` or `updateThemes`.
- Keep `stylesheets` out of equality with `@EquatableIgnored`.
- Context value copies share one cache. Keep `get(_:)` non-mutating and create each stylesheet once per `(type, traits, themes)` key by writing through the copy-on-write box's `_unsafeUnderlyingValue`. Expose box internals through `@_spi(CopyOnWrite)` for this write and tests.
- Trait/theme changes move the lookup key without evicting old entries. Resolve fresh sheets through lookups; reading `context.stylesheets` does not re-resolve. See `BStylesheets.swift`'s eviction TODO and `BStylesheetCacheSharingTests`.

- **Scale authored geometry with `BScaledDimension` during slicing.** Pass the slice's content-size category explicitly.

- Select `BModeVarying` values with the slice's explicit mode. Keep product theme definitions in consumer modules.

- **Keep both size classes registered in `BTraits.system`.** Expose only compact and regular values. Normalize unavailable UIKit values to compact; do not infer size classes from device identity or measured bounds.

## Testing

Run `BroadwayCoreTests` in `StuffTestHost` (`./test BroadwayCoreTests`).
