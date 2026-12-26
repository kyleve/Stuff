# 02 — Welcome cards for confirmed stops

- Status: complete
- Depends on: None
- Shared context: [Overview](README.md)

## Summary

A traveler can stop in an untracked region or simply pass through it, and a single GPS fix cannot distinguish those trips.

1. **Show welcome cards for confirmed stops, including eligible places outside the tracked list.**
2. **Choose all regions, tracked regions or no greetings on this device.** Changing that preference leaves the journal and tracked choices alone.

## A week in an untracked province

A traveler can spend a week in Ontario without wanting Where to count Ontario as a tracked region.
The old foreground lookup could miss that entire trip.
Simply expanding its map would introduce another problem.
A single good fix in Ontario could come from someone passing through.

This step separated three questions.
Where is the device?
Has the traveler stopped?
Does the traveler want a greeting here?
The answer to the last question can be no even when the first two answers matter for the return trip.

[Step 03](03-arrival-notifications.md) uses the same stop for alerts.
This step covers [all three stories](README.md#user-stories) through [R-01 to R-03 and the picker in R-06](README.md#requirements).
The [scope boundaries](README.md#scope-boundaries) keep the choice local and preserve the journal.

## Saving a greeting preference without replacing tracked regions

The three-way picker replaced the Appearance toggle and moved to **Settings → Regions** with the DEBUG card reset.
Search opens the [Regions sheet](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift) and carries focus through loading.
The [Your Places & Your Year guide](../../Where/WhereUI/Sources/Settings/FeaturePreviews/PlacesYear/PlacesYearFeaturesView.swift) explains the picker.
The shared onboarding draft stays independent.

[WherePreferences](../../Where/WhereCore/Sources/Preferences/WherePreferences.swift) honors an explicit new selection first.
Otherwise old Off becomes **None**.
Old On, a missing preference and a new install all select **All regions**.
**My regions** limits greetings to tracked places.

The sheet stages edits across navigation.
Tapping Cancel or swiping the sheet away discards them.
On Done, [RegionsSettingsDraft](../../Where/WhereUI/Sources/Regions/RegionsSettingsDraft.swift) saves changed membership and appearance before applying the local choice through [YearReportModel](../../Where/WhereUI/Sources/Model/YearReportModel.swift).
If the write fails, the draft stays open for another try.

Review caught a case where those two saves must be independent.
If loading membership fails, the empty list on screen says nothing about what the journal contains.
The sheet disables membership editing and permits a change to greetings alone.
That also works when the traveler has no tracked regions.
Changing the list still requires a valid selection and a journal write.

## How Where establishes a stop

[WhereServices](../../Where/WhereCore/Sources/WhereServices.swift) owns one [RegionArrivals](../../Where/WhereCore/Sources/Location/RegionArrivals.swift) actor for the recording session.
The initial sketch put observation in a general post-save callback.
In the merged code [LocationIngestor](../../Where/WhereCore/Sources/Location/LocationIngestor.swift) can distinguish a newly committed local sample from a replay before it calls that callback.
It passes only the live sample to arrivals.
A bounded foreground lookup can also contribute evidence.

```mermaid
flowchart TD
    Live["Committed local fix or live visit"] --> Identify["Identify a named region"]
    Lookup["Foreground fix"] --> Identify
    Identify --> Evidence{"Enough evidence of a stop?"}
    Evidence -->|Yes| Remember["Remember the stop, even outside My regions"]
    Remember --> Change{"New eligible arrival?"}
    Change -->|Yes| Save["Save one arrival ID"]
    Save --> Card["Pending card for active scenes"]
    Save --> Alert["Check alert eligibility only for a committed observation"]
```

### Which region contains the fix?

[CurrentRegionResolver](../../Where/WhereCore/Sources/Location/CurrentRegionResolver.swift) asks [tracked geometry](../../Where/WhereCore/Sources/RegionAttribution.swift) for one match that supplies both membership and distance to the boundary.
On a miss it consults the lazy [Elsewhere catalog](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift).
An uncertain tracked match ends the lookup.
Trying the catalog again there could give a border fix undeserved confidence.

Horizontal uncertainty must be at most 1 km and strictly less than the distance to the boundary.
Older committed observations can help establish a pattern.
The confirming fix must be fresh, within 60 seconds.
An unknown region or **Other** supplies no named destination.

### What distinguishes a stop from slow travel?

[RegionStopEvidence](../../Where/WhereCore/Sources/Location/RegionStopEvidence.swift) accepts either a stationary series or a live system visit with independent confirmation.
For a series, it uses the stationary modes of [FlightGroundInference](../../Where/WhereCore/Sources/DataResolution/Flights/FlightGroundInference.swift).
Both stationary modes need at least three distinct observations in the same region, at least a minute apart, each accurate to 250 m or better.

| Sampling pattern | Span needed | Longest window | Largest gap |
| --- | --- | --- | --- |
| Frequent fixes | 10 minutes | 30 minutes | 10 minutes |
| Sparse fixes | 20 minutes | 60 minutes | 30 minutes |

A slow drive can stay inside the flight policy's 2 km radius and below its ground speed limit.
The welcome check also requires overlapping position uncertainties and rejects speed that reliably indicates motion.
Even a fix too early to count can break the sequence.
Repeated observations and elapsed time alone add no evidence.

For a visit, [CoreLocationSource](../../Where/WhereCore/Sources/Location/CoreLocationSource.swift) passes the live arrival or departure alongside the sample.
Only an ongoing visit with a known arrival qualifies.
A separate fresh fix must come later, in the same region, within 2 km including both uncertainties.
The detector can reuse that fix if the visit callback arrives second.
Ended, unknown and superseded visits cannot confirm a new stop.

If the visit still needs a fix, the ingestor starts one bounded request and lets ingestion continue.
Waiting inline would hold up the streamed reply that needs to commit.
A newer request supersedes the old one, and closing recording cancels and awaits the outstanding work.
Failure leaves the stop unconfirmed.
Visit metadata stays out of the durable retry queue and backup.

## What survives reopening Where

The actor saves confirmed state before telling subscribers.
It checks the [installation identity](../../Where/WhereUI/Sources/Launch/InstallationRecordingContextStore.swift), which is excluded from backup, and the journal's data generation.
Copying preferences to another device or replacing the data cannot carry a pending card across that boundary.
Incomplete evidence expires when recording closes.
Work returning after a change in authority, settings or generation must still match the current session.

| Event | Effect on the next greeting |
| --- | --- |
| First stop | Adopt a legacy saved region once if available. Without history, establish a quiet starting point. The DEBUG reset can request a first card without triggering a same-stop alert. |
| Same stop confirmed again | Refresh supporting evidence and keep the original arrival ID and acknowledgements. |
| Different named stop | Replace any older pending card. Remember even a quiet Ontario stop under My regions so the next New York stop is a return. |
| Switch between All and My, or edit tracked regions | Drop unfinished evidence, retain a valid last stop and discard an ineligible card. A setting change cannot create an arrival. |
| Select None | Clear history and pending work, even with recording off. Re-enabling starts quietly. |

A correction or device removal can invalidate supporting observations.
The actor keeps sample IDs, times and regions so it can withdraw affected evidence or a pending card.
Correcting history never creates a welcome.
[PR #573](https://github.com/kyleve/Stuff/pull/573) later made the ingestor check the capture device when accepting a fix.
That preserves the same local rule at `e7f6b738b`.

## When a card can appear

[MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) follows the actor while the scene is active.
On opening, [LocationWelcomeModel](../../Where/WhereUI/Sources/Primary/LocationWelcomeModel.swift) checks that a fresh fix agrees with a saved card.
A different or unavailable location keeps that card hidden.
The delayed progress indicator and location permission recovery remain available.

A newly confirmed live stop can arrive while that opening lookup is still running.
Review found that a failed lookup could hide the new card.
The model now distinguishes a new live ID from a restored one and continues listening when recording reopens.
Dismissing a card consumes only the matching ID.
The [welcome presentation](../../Where/WhereUI/Sources/Shared/AGENTS.md#developer-and-welcome-behavior) retains the configured or fallback style.
The wording no longer promises a tracked day in an untracked province.

## Acceptance and verification

Branch commit `8365d27cd` contains the independently reviewed card changes that merged in [#624](https://github.com/kyleve/Stuff/pull/624).
The November 29 checks ran on iPhone 17, iOS 27.2.

| Evidence | What it established |
| --- | --- |
| `./test WhereCoreTests WhereUITests WhereTests` | All 1,707 tests in the isolated implementation passed. [Preference](../../Where/WhereCore/Tests/WherePreferencesTests.swift) and [report model](../../Where/WhereUI/Tests/YearReportModelTests.swift) tests exercise migration, a failed load and retry after a failed save. |
| [Arrival tests](../../Where/WhereCore/Tests/RegionArrivalsTests.swift) and [heartbeat regression](../../Where/WhereCore/Tests/RegionArrivalHeartbeatTests.swift) | Cover the return trip, jitter versus slow motion, visit ordering, stale evidence, corrections and sparse observations across a routine 15-minute check-in. |
| [Resolver](../../Where/WhereCore/Tests/CurrentRegionResolverTests.swift) and [presentation](../../Where/WhereUI/Tests/LocationWelcomeModelTests.swift) tests | Cover a buffered location wake, permission loss, reopening recording and a new arrival during a failed lookup. |
| `./test --snapshots --record never --review` | All 90 references passed across Regions, Appearance, Make It Yours, Your Places & Your Year, RegionWelcomeCard and MainTabs. Review covered 37 updates, both themes, large type and adaptive Settings. The five card theme sheets matched pixel for pixel at this stage. Unaffected adaptive and Elsewhere references passed within tolerance. |
| Other checks | Architecture, Swift formatting, all nine string catalogs and `git diff --check` passed. |

The [combined record](03-arrival-notifications.md#what-the-merged-pr-verified) covers later review changes, including preserving the saved UUID encoding and exercising the shared alert and card.
This step is complete.
