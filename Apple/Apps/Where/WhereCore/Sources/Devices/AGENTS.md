# Recording-device contracts

Read the [module contract](../../AGENTS.md) and the [repository contract](../../../../../../AGENTS.md) first.

- **`DeviceRecordingController` owns this installation's local recording choice
  and physical GPS state.** Serialize mutations across awaits. Fail closed when
  the current identity is removed. Stamp every ingested GPS sample with the
  current installation ID. Apply `LocationHistoryReader` to every user-facing
  projection. A remote device may rename or remove an installation. Removal
  tombstones apply globally. Only the installation itself can change its recording
  consent or publish its advisory check-ins. Backups alone read lossless raw
  samples and device/removal timelines, excluding non-restorable check-ins.
- On initial registration with recording enabled and Always access, admit the buffered location wake through the generation and consent cutoff before consuming it. Off or removed devices drain while closed. A routine heartbeat preserves the same admitted generation, cutoff and monitoring mode. Guards: `RegionArrivalHeartbeatTests` and `CurrentRegionResolverTests.backgroundVisitConfirmsUntrackedOntarioAndKeepsItsCardForForeground`.
- Keep recording consent beside the backup-excluded installation identity.
  Phone onboarding recommends On only when no other active device recently
  reported recording. Tablet/other devices and explicit rejoins recommend Off.
- A rename or clear preserves the installation ID on historical samples.
  Resolve that ID to the latest nickname, or the installation's hardware name
  when no nickname is set. Keep names available after removal.
  See [device storage](../../README.md#location) and the [backup format](../../BACKUP_FORMAT.md) for the current representation.
