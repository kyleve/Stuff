# Ship app updates independently and keep devices paired

- Revision 9d1e8568-a254-49e2-a651-f22c0be1a273
- Recorded 2026-12-10T00:04:19Z by Codex
- Parents [5bd56c80-2395-4742-9b0e-90bacc71520b](../5bd56c80-2395-4742-9b0e-90bacc71520b-start-reading-a-new-pr-sooner/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The owner wants to ship a toolbar fix without restarting the mini. We moved upgrades ahead of the physical phone trial so that both devices can use the faster reader and subsequent updates can keep their pairing.

- 06-api.md replaces the proposed 0011 credential importer with one final pairing. Q-32 now matches API versions independently of download numbers. The release example shows when each device works, how to stop a partial release and why the proposed InstallerKit channel needs a narrow controller change. Recovery keeps uncertain GitHub submissions on hold.
- SYNC.md applies that compatibility check on reconnect. 05a-phone.md reuses the new pairings, records the retired 0011 listing and carries the installed handoff trial. 07-ios.md follows that trial and checks both update routes.
- 04f-performance.md and illustrations/first-visit.svg capture the measured first visits since the previous proposal. Reusing history helped neighboring PRs. An empty store still takes seconds. Separate those service timings from the upcoming device measurements.
- README.md records the owner’s decision to continue in one PR, the earlier performance evidence, the new order and the two reviews. Keep the old stack as history and leave the installed 0011 set together until a scheduled switch.


## Changed sources

- [04f-performance.md](../9d1e8568-a254-49e2-a651-f22c0be1a273-ship-app-updates-independently-and-keep-devices-/files/04f-performance.md.source)
- [05a-phone.md](../9d1e8568-a254-49e2-a651-f22c0be1a273-ship-app-updates-independently-and-keep-devices-/files/05a-phone.md.source)
- [06-api.md](../9d1e8568-a254-49e2-a651-f22c0be1a273-ship-app-updates-independently-and-keep-devices-/files/06-api.md.source)
- [07-ios.md](../9d1e8568-a254-49e2-a651-f22c0be1a273-ship-app-updates-independently-and-keep-devices-/files/07-ios.md.source)
- [README.md](../9d1e8568-a254-49e2-a651-f22c0be1a273-ship-app-updates-independently-and-keep-devices-/files/README.md.source)
- [SYNC.md](../9d1e8568-a254-49e2-a651-f22c0be1a273-ship-app-updates-independently-and-keep-devices-/files/SYNC.md.source)
- [illustrations/first-visit.svg](../9d1e8568-a254-49e2-a651-f22c0be1a273-ship-app-updates-independently-and-keep-devices-/files/illustrations/first-visit.svg.source)
