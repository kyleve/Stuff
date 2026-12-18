# Keep test runs isolated and recover after crashes

- Revision b3fc0bc2-fab7-4b74-bd38-e37373de88e0
- Recorded 2026-12-18T17:19:53Z by Codex
- Parents [cd3af4a4-7477-4169-aa0d-c928af378516](../cd3af4a4-7477-4169-aa0d-c928af378516-test-real-http-messages-in-memory/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

- `08b-test-world.md` gives `ReviewTestWorld.run` responsibility for isolated files, devices and tasks, including partial setup and thrown tests. The owner asked on December 18 for proof that data cannot leak or build up. The run layout, ownership checks and crash cases distinguish abandoned data from an active parallel test. Repeated runs measure disk use. The lost receipt example also specifies when notifications resume so a test cannot leave recovery work behind.
- `08c-sync-coverage.md` carries the same cleanup obligations into new scenarios and requires a fresh disk and interruption check before completion. The R-17 example shows which work one cross-device test can cover.
- `README.md` records the decision, R-42, supporting source at 3be2486c7, review focus and readiness. The observed cleanup gaps justify these tests without claiming that disk growth has already been measured.


## Changed sources

- [08b-test-world.md](../b3fc0bc2-fab7-4b74-bd38-e37373de88e0-keep-test-runs-isolated-and-recover-after-crashe/files/08b-test-world.md.source)
- [08c-sync-coverage.md](../b3fc0bc2-fab7-4b74-bd38-e37373de88e0-keep-test-runs-isolated-and-recover-after-crashe/files/08c-sync-coverage.md.source)
- [README.md](../b3fc0bc2-fab7-4b74-bd38-e37373de88e0-keep-test-runs-isolated-and-recover-after-crashe/files/README.md.source)
