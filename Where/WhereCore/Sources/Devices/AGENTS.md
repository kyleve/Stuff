# Recording-device contracts

Read the [module contract](../../AGENTS.md) and the [repository contract](../../../../AGENTS.md) first.

- **`DeviceRecordingController` owns this installation's local recording choice
  and physical GPS state.** Serialize mutations across awaits. Fail closed when
  the current identity is removed. Stamp every ingested GPS sample with the
  current installation id. Apply `LocationHistoryReader` to every user-facing
  projection. Persist immutable profiles, nickname events, global removal
  tombstones, and target-owned advisory check-ins separately. A remote device
  may rename or remove an identity. It must never change another installation's
  local consent. Backups alone read lossless raw samples and device/removal
  timelines, excluding non-restorable check-ins.
- On initial registration with recording enabled and Always access, admit the buffered location wake through the generation and consent cutoff before consuming it. Off or removed devices drain while closed. A routine heartbeat preserves the same admitted generation, cutoff and monitoring mode. Guards: `RegionArrivalHeartbeatTests` and `CurrentRegionResolverTests.backgroundVisitConfirmsUntrackedOntarioAndKeepsItsCardForForeground`.
- Keep recording consent beside the backup-excluded installation identity.
  Phone onboarding recommends On only when no other active device recently
  reported recording. Tablet/other devices and explicit rejoins recommend Off.
- Keep historical device-name lookups inclusive of removed profiles.
  Use the latest saved nickname or the profile's hardware name.
