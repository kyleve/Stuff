# Where — Feature contracts

Read the [repository contract](../../../AGENTS.md) first. Module READMEs own APIs; module instructions own local contracts.

Where combines passive GPS and user assertions into per-day region presence.
A day can count for multiple regions. Effective sample attribution and additive manual entries contribute unless an authoritative overlay replaces them.
Device removal and GPS corrections change effective attribution; preserve raw observations for review and backup.

## Layering

- WhereCore depends on RegionKit. WhereUI owns app presentation. App extensions use extension-safe presentation modules for shared UI and labels.
- WhereCore owns domain rules, persistence, and side effects. WhereUI models own observable mirrors, lifecycle wiring, and UI intents. Views own presentation; app targets compose services.
- UI reaches domain behavior through injected `WhereServices`, never the store or location source directly. Keep direct service construction and `WhereServices.forTesting` in WhereCore, tests, and WhereUI's `PreviewSupport`. Guard: `where.services_composition_ownership`.
- Mutate the store only inside `WhereStore.perform`. Pass values across that boundary, never SwiftData records.
- When a write depends on stored data that can change, check the condition inside the [write transaction](WhereCore/AGENTS.md#persistence-and-generations).
  Keep an earlier read only if it serves a separate purpose. For example, if onboarding shows the picker only when no regions are saved, it needs an early read.
  The transaction that saves the first selection must check again so it preserves any choices iCloud imported while the picker was open.
- Committed writes notify `WhereStore.changes()`. Readers refresh from that signal; write intents do not refresh inline.
- The DEBUG Inspector runtime is selected before launch, is not a `WhereScope`, and must not construct regular app services.

## Required task guidance

Read matching guidance before changing or reviewing the behavior, including tests and callers outside the owning directory.

| Task | Required guidance |
| --- | --- |
| Logging, performance, or launch budgets | [Logging and spans](Guidance/logging.md) |
| GPS acquisition, live-region confidence, or ingestion | [Location contracts](WhereCore/Sources/Location/AGENTS.md) |
| Recording consent, device identities, or recording onboarding | [Recording-device contracts](WhereCore/Sources/Devices/AGENTS.md) |
| Manual entries or their audit records | [Manual-entry contracts](WhereCore/AGENTS.md#manual-entries) |
| Scopes, startup, onboarding, reset, demo, or Flyover ownership | [Launch and demo](Guidance/launch.md) |
| UI, navigation, localization, or previews | [Presentation](Guidance/presentation.md) |
| Dates, calendars, ranges, or day persistence | [Dates](Guidance/dates.md) |
| Physical-device installation, archives, or signing | [Installation](Guidance/installation.md) |
| Any Where test or fixture change | [Testing](Guidance/testing.md) |

New regions are data, not enum cases: see [RegionKit](RegionKit/README.md#adding-a-region).
