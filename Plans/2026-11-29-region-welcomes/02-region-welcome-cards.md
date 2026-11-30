# 02 — Welcome cards for confirmed stops

- Status: complete
- Depends on: None
- Shared context: [Overview](README.md)

## Deliverable

Show one card for an eligible arrival once the device confirms a stop. Keep it available on the next foreground activation if the stop happened in the background. [US-01 and US-02](README.md#user-stories) cover the traveler and alert recipient. US-03 and R-06 cover the picker and its search route. This step owns the region scope and upgrade (R-01), eligibility and return behavior (R-02), and the confirmed event both channels consume (R-03). Alert delivery belongs to [plan 03](03-arrival-notifications.md). [Requirements](README.md#requirements) · [Scope boundaries X-01 through X-03](README.md#scope-boundaries)

## Design

```mermaid
flowchart LR
    Live["Committed local GPS + live visit metadata"] --> Arrival["Region arrival actor (proposed)"]
    Fix["Existing bounded foreground lookup"] --> Arrival
    Arrival --> State["State for installation and data generation"]
    Arrival --> Card["MainTabs / LocationWelcomeModel"]
    Arrival --> Alert["Confirmed event for the alert consumer"]
```

[WhereServices](../../Where/WhereCore/Sources/WhereServices.swift) owns one proposed actor per scope. It receives values from the existing ingestor and foreground resolver. It serializes stop decisions, commits a stable arrival ID and region before publication, and exposes the current pending card on subscription. Notification acknowledgement and card dismissal are independent.

```swift
// Proposed Core interface. Existing location acquisition supplies the inputs.
actor RegionArrivals {
    func observe(_ observation: LiveObservation, admission: ArrivalAdmission) async
    func updates() -> AsyncStream<ArrivalState>
    func dismissCard(for id: ArrivalID)
}
```

## Steps

1. **Stage the scope in Settings → Regions.** Replace the Appearance toggle with a **Region welcome cards** picker offering **All regions**, **My regions**, and **None**. Read the new device-local selection first. With no selection, the old off value means None. Old on, missing old value and fresh install mean All regions. Keep the [Regions sheet](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift) draft through navigation. Done saves changed primary picks before applying the scope. A save failure retains the draft. Cancel, including swipe dismissal, discards it. Allow scope-only Done with zero picks or when loading the existing picks failed. Skip the primary-region write in that case. Continue validating changed membership and never persist the empty fallback as a replacement for unreadable picks. Replace [YearReportModel](../../Where/WhereUI/Sources/Model/YearReportModel.swift)’s Boolean mirror and route Settings search to the focused picker in the sheet. Move the DEBUG card reset and update Explore Features copy.
2. **Identify a named region with confidence.** Factor [CurrentRegionResolver](../../Where/WhereCore/Sources/Location/CurrentRegionResolver.swift)’s recording authority, fix freshness (60 seconds), accuracy (1 km), and strict boundary-distance checks into shared live validation. Evaluate older anchor quality at observation time and require a fresh confirmation. Prefer a confident tracked match. An uncertain tracked match vetoes confirmation. On a tracked miss, query the same lazily loaded catalog geometry used by [ElsewhereResolver](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift), with overlap-aware boundary distance. Pin tracked membership and geometry to one snapshot. My regions still identifies a confirmed named stop outside the tracked set to recognize a subsequent return. Other and ambiguous borders supply no destination. Preserve ordinary attribution, totals, and corrections.
3. **Confirm the stop.** Feed the current installation’s committed live sample through the [ingestor post-persist hook](../../Where/WhereCore/Sources/Location/LocationIngestor.swift). Keep one bounded window per candidate. Share the stationary and sparse-stationary predicates from [FlightGroundInference](../../Where/WhereCore/Sources/DataResolution/Flights/FlightGroundInference.swift) and retain the flight analyzer’s moving mode for its existing callers. Require three independent anchors near the origin, consistent intermediate observations and plausible motion. The dense path spans at least 10 minutes within 30, the sparse path at least 20 within 60. Apply the existing accuracy, gap and radius limits. Motion or spatial contradictions interrupt the candidate. Use the flight policy’s windows as upper bounds. Its ground-speed ceiling and 2 km radius also admit slow motion. Require positive evidence of stationarity within those bounds. A reliably moving speed or directional displacement beyond the combined position uncertainty vetoes a stop. Test a slow drive entirely within that radius alongside a stationary GPS-jitter fixture. A lone fix or silence cannot confirm a stop.
4. **Recognize a system visit.** Carry actual arrival/departure metadata beside the sample on [CoreLocationSource](../../Where/WhereCore/Sources/Location/CoreLocationSource.swift)’s single ingestion stream. An ongoing visit with a known arrival and open departure can confirm with an independent fresh fix in the same confident region, within the stationary radius including both accuracies. A departure invalidates the visit. Reject ended, unknown or superseded visits, contradictory movement and stale fixes. Keep metadata transient. Preserve stored sample timestamps, outbox and backup shapes. Use passive updates and the existing bounded foreground request. For an eligible ongoing visit in the background, reuse a recent independent fix or request one coalesced, bounded fix under existing recording authority. Dispatch this one-shot outside the post-commit hook so ingestion can finish the confirming write. Failure leaves the candidate unconfirmed until another real observation arrives. Deduplicate coalesced capture/foreground fixes by sample identity and observation time.
5. **Remember stops and pending cards.** Maintain the last confirmed named stop, latest eligible arrival and channel acknowledgements in one device-local value keyed by the backup-excluded [installation identity](../../Where/WhereUI/Sources/Launch/InstallationRecordingContextStore.swift) and data generation. Inject the identity into Core. A copied preference from another installation cannot restore a pending greeting. Adopt an existing saved region as baseline once. Missing history establishes a quiet first stop. Preserve explicit DEBUG reset semantics for the card alone. A confirmed out-of-scope stop advances the baseline without publication. A newer confirmed stop supersedes stale pending presentation. Reopening in the same region cannot recreate a dismissed card. On None, cancel pending work and freeze observation. For All ↔ My or a tracked-set edit, preserve a valid last stop, re-evaluate pending eligibility and discard obsolete candidates. Re-enabling from None seeds the next confirmed stop quietly. A settings edit alone never creates an arrival.
6. **Revalidate across lifecycle changes.** Reject drain-only replay, remote samples, imports and history edits as arrival triggers. On corrections or removals affecting candidate evidence, discard invalid evidence and stale pending cards. Recheck recording authority, generation, cancellation and scope revision after asynchronous lookups. Join work on retirement. Restore or replacement starts quietly in its new generation. [MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) subscribes throughout active presentation so a later stop can appear on the current tab. Preserve the bounded finding accessory and permission recovery. On reactivation, show a pending card only after the bounded fix reconfirms its region. Keep it hidden through an unavailable or different-region fix. Reuse the card’s configured or fallback style. Dismiss only its matching event.

## Acceptance and verification

Run from the repository root.

| Coverage | Required evidence |
| --- | --- |
| R-01 | `./test --only WhereCoreTests/WherePreferencesTests --only WhereUITests/SettingsSearchTests --only WhereUITests/YearReportModelTests`. Exercise each upgrade, relaunch, Done, Cancel, zero picks, failed loads and failed saves. Inspect focused search and Regions snapshots. |
| R-02, R-03 | Add a RegionArrivalsTests suite to WhereCoreTests. A confirmed New York → Ontario → New York trip yields Ontario and New York in All, only New York in My regions, neither in None. Drive-by, flyover, displaced same-region anchors, contradictory intermediate speed, repeated fixes, border uncertainty and ended/reordered visits stay quiet. Test dense, sparse and ongoing-visit positive cases. |
| R-03, exclusions | Run `./test WhereCoreTests` and `./test WhereUITests`. Cover cancellation, revocation, reset, corrected evidence, generation rotation, copied preferences on a new installation with the same generation, replay, relaunch and an active scene. Check a background consumer acknowledgement leaves the matching card pending. Compare journal attribution and Elsewhere before and after. Run `./test WhereUISnapshotTests`, `./test --architecture-only` and `./xcstrings --lint`. |

## Recovery, progress and resume

Discard invalid state and establish a quiet baseline. Preserve a committed event across relaunch and ignore stale acknowledgements by ID. Update module READMEs and the location, preference and [shared welcome contracts](../../Where/WhereUI/Sources/Shared/AGENTS.md) with the verified behavior. Preserve previous presentation behavior for the DEBUG reset and scope-local demo/preview fixtures. Keep the shared onboarding draft free of welcome preferences.

- [x] Implement the Regions scope picker and migration, named-region identification, confirmed-stop evidence, and pending-card handoff. All regions includes untracked Ontario. My regions recognizes the Ontario stop quietly and welcomes the next confirmed return to tracked New York.
- [x] On November 29, 2026, `./test WhereCoreTests WhereUITests WhereTests` passed all 1,707 tests in the isolated implementation on iPhone 17, iOS 27.2. Recording integration tests covered the initial buffered location wake, the 15-minute check-in and a foreground permission downgrade. The active-scene regression covered a persisted card while authority was closed at activation and while a foreground lookup was still pending. An independently confirmed new stop survives a failed foreground lookup.
- [x] `./test --architecture-only`, `./swiftformat --lint`, `./xcstrings --lint` and `git diff --check` passed. The catalog check covered all nine catalogs.
- [x] All 90 image references passed with `./test --snapshots --record never --review` across Regions, Appearance, Make It Yours, Your Places & Your Year, RegionWelcomeCard and MainTabs. Review of 37 updated references included both themes, large type and the adaptive Settings detail where the previous toggle was visible. The five card theme sheets matched pixel for pixel. Unaffected adaptive and Elsewhere references passed within their tolerances.
- [x] Independently reviewed and delivered the confirmed-stop card in commit `8365d27cd` on [PR #624](https://github.com/kyleve/Stuff/pull/624). The combined notification path and device field-check limit are recorded in [03](03-arrival-notifications.md).
