# Ingestor quiesce

Models [`LocationIngestor.quiesce()`](../../../Apple/Apps/Where/WhereCore/Sources/Location/LocationIngestor.swift)
during reset: once quiesce completes, no sample persist may land after teardown.

## Correspondence

| Model | Production |
| --- | --- |
| `acceptsSamples` | ingest gate shut by quiesce |
| `inFlightPersist` | persist await boundary |
| `quiescePhase` | idle → begin → awaiting → done |
| `postQuiescePersist` | any persist completing while `done` |

## Properties

- `NoAcceptAfterQuiesceBegin`
- `NoPersistAfterQuiesceDone` (`~postQuiescePersist`)
- `MonitoringOffAtQuiesceDone`

## Result

**Verified for these model bounds and assumptions** on `Current.cfg`.
`Broken.cfg` (accepts samples through quiesce) falsifies `NoPersistAfterQuiesceDone`.

Swift guard: [`LocationIngestorTests.quiesceStopsPersistingFurtherSamples`](../../../Apple/Apps/Where/WhereCore/Tests/LocationIngestorTests.swift).

Outbox save failure is covered by
`LocationIngestorTests.failedOutboxWriteStopsRecordingWithTheSampleStillInMemory`. Retry eviction
remains excluded from this model (see [Where backlog](https://linear.app/kve/view/1cdf347a9c54)).

Run: `./tla-check IngestorQuiesce`
