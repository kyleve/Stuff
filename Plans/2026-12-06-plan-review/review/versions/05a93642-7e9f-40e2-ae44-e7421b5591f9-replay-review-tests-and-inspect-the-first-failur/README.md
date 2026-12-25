# Replay review tests and inspect the first failure

- Revision 05a93642-7e9f-40e2-ae44-e7421b5591f9
- Recorded 2026-12-18T17:39:47Z by Codex
- Parents [b3fc0bc2-fab7-4b74-bd38-e37373de88e0](../b3fc0bc2-fab7-4b74-bd38-e37373de88e0-keep-test-runs-isolated-and-recover-after-crashe/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

- `08b-test-world.md` adds a readable recording, a controlled rerun and budgets for refresh work. The owner requested the five deterministic additions on December 18. A retry can hide wasted requests or a brief duplicate. The CI control retrieves the report after the test process exits, so cleanup cannot erase the only evidence. The revised phone example names the signal and clock controls so the pending save remains observable.
- `08c-sync-coverage.md` and `illustrations/harness-timeline.svg` show the same temporary duplicate as the text report. Test safety rules at each observable change, reuse synthetic reviews and let a developer inspect a recording without running it. The GitHub example keeps a separate risk clear when two unrelated comments have identical text.
- `README.md` links those decisions to US-22 and R-43 through R-45, explains where to count real work and preserves the schedule for later review. The owner requested planning only and explicitly deferred random actions and automatic reduction of failing sequences.


## Changed sources

- [08b-test-world.md](../05a93642-7e9f-40e2-ae44-e7421b5591f9-replay-review-tests-and-inspect-the-first-failur/files/08b-test-world.md.source)
- [08c-sync-coverage.md](../05a93642-7e9f-40e2-ae44-e7421b5591f9-replay-review-tests-and-inspect-the-first-failur/files/08c-sync-coverage.md.source)
- [README.md](../05a93642-7e9f-40e2-ae44-e7421b5591f9-replay-review-tests-and-inspect-the-first-failur/files/README.md.source)
- [illustrations/harness-timeline.svg](../05a93642-7e9f-40e2-ae44-e7421b5591f9-replay-review-tests-and-inspect-the-first-failur/files/illustrations/harness-timeline.svg.source)
