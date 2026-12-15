# BroadwayCore – Module Shape

See [README.md](README.md) for the foundation API. Keep BroadwayCore free of app and sibling-module imports.

Read the root [`AGENTS.md`](../../../AGENTS.md) and the group [`../AGENTS.md`](../AGENTS.md) first.

## Scope & invariants

- **Share only the stylesheet cache across context copies.** Derive the key from the merged traits and themes on each read. Keep earlier entries for callers that return to those inputs. Cache identity and contents must stay out of equality.
- Keep lookup synchronous for SwiftUI environment getters. Initializers can resolve other sheets, so run them outside the cache lock. Concurrent misses can compute the same sheet twice. Return the first published value to both callers and keep cycle detection local to each dependency chain. See `BStylesheetCacheSharingTests`.

- **Scale authored geometry with `BScaledDimension` during slicing.** Pass the slice's content-size category explicitly.

- Select `BModeVarying` values with the slice's explicit mode. Keep product theme definitions in consumer modules.

- **Keep both size classes registered in `BTraits.system`.** Expose only compact and regular values. Normalize unavailable UIKit values to compact; do not infer size classes from device identity or measured bounds.

## Testing

Run `BroadwayCoreTests` in `StuffTestHost` (`./test BroadwayCoreTests`).
