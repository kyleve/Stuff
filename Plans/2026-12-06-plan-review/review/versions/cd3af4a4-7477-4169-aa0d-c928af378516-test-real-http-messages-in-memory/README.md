# Test real HTTP messages in memory

- Revision cd3af4a4-7477-4169-aa0d-c928af378516
- Recorded 2026-12-18T17:07:02Z by Codex
- Parents [f3b574b1-2ca5-4483-bf17-5eb756399dda](../f3b574b1-2ca5-4483-bf17-5eb756399dda-test-sync-between-two-devices-and-one-mini/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

- `08b-test-world.md` moves the simulated connection below the real client and router at the owner’s December 18 request. A typed fake could hide a broken message format. The diagram and truncated receipt show what the phone has to do after the mini commits. The design keeps test fakes out of shipping targets, preserves the address and authentication checks and separates in-memory checks from real network trials.
- `08c-sync-coverage.md` extends the coverage inventory to request and response failures, cache and ordering metadata and interrupted data. The example distinguishes matching text from the recorded GitHub comment identity so a lookalike cannot settle an uncertain send.
- `README.md` records the owner’s decision, constraints, review questions, evidence at 93e6ad667 and checks needed before implementation. The earlier two examples and their order remain in place.


## Changed sources

- [08b-test-world.md](../cd3af4a4-7477-4169-aa0d-c928af378516-test-real-http-messages-in-memory/files/08b-test-world.md.source)
- [08c-sync-coverage.md](../cd3af4a4-7477-4169-aa0d-c928af378516-test-real-http-messages-in-memory/files/08c-sync-coverage.md.source)
- [README.md](../cd3af4a4-7477-4169-aa0d-c928af378516-test-real-http-messages-in-memory/files/README.md.source)
