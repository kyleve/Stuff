# Log routing

Models [`WhereScope.LogRouting`](../../../Apple/Apps/Where/WhereUI/Sources/Model/WhereScope.swift): only the
active scope registers on the process-global log sink. a late store for a
shadowed scope is remembered but not attached.

## Correspondence

| Model | Production |
| --- | --- |
| `activeScope` | `WhereModel` active real/demo/none |
| `realRouting` / `demoRouting` | per-scope `LogRouting` phase |
| `globalSinkOwner` | `Periscope.shared` registration |

## Properties

- `GlobalSinkSingleOwner`
- `ShadowedScopeNeverRoutes`
- `ActiveScopeRecordsReachSink`

## Result

**Verified for these model bounds and assumptions** on `Current.cfg`.
`Broken.cfg` (attach on late open while shadowed) falsifies `ShadowedScopeNeverRoutes`.

Swift guard: [`DemoModeTests.aLogStoreOpeningLateNeverAttachesToAShadowedScope`](../../../Apple/Apps/Where/WhereUI/Tests/DemoModeTests.swift).

Note: static `WhereLog` bypass in Flyover remains tracked separately in [Where backlog](https://linear.app/kve/view/1cdf347a9c54).

Run: `./tla-check LogRouting`
