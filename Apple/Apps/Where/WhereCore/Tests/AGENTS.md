# WhereCore test and fixture contracts

Read the [module contract](../AGENTS.md) and [repository contract](../../../../../AGENTS.md) first.

## Testing

`WhereCoreTests` uses Swift Testing. Read the [Where testing contracts](../../Guidance/testing.md) for its host, stores, and injected location/remote-import seams.
Before a fix request, `CoreLocationSourceTests` must replace one-shot controls with a `CurrentLocationRequestDriving` fake.
Never start passive monitoring in those tests. Reach internal types through `@testable import WhereCore`.

Keep raw flight archives and export configurations outside Git. Preserve the complete selected GPS window before minimizing a regression.
Verify transformation fidelity with `FlightFixtureExporterTests` and write expected flight behavior independently of detector output.
Require explicit `coordinateMode: preserve` to export original coordinates. Keep coordinate provenance in the JSON fixture's `coordinates` field.
Keep recorded windows in `Tests/Fixtures/Flights/` as `RecordedFlightFixture` JSON. Load them from the test bundle and keep expected behavior in Swift tests.
The [recorded-fixture procedure](../README.md#recorded-flight-fixtures) covers extraction and publication.

`InMemoryKeyValueStore` and the noop schedulers/refreshers are plain `public`
production API, not test scaffolding. Demo mode assembles a session out of
them. Do not restore the `@_spi(Testing)` + `#if DEBUG` gating the first two
once carried (#150).

Use `WhereServices.forTesting(...)` for isolated tests and previews. Its DEBUG-only
testing SPI supplies no-op notification schedulers, a widget refresher and an outbox.
Ordinary writes run the reconcilers, so tests that exercise delivery should inject
the relevant spy. The shipping `make(...)` factory requires explicit collaborators.
App Intents inherit those collaborators through `forIntents(sharingStoreOf:)`.
