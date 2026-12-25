# 01 — Use location fixes for flight and border speeds

- Status: ready
- Depends on: None
- Shared context: [Overview](README.md)

## Deliverable

Where can reject a real airport stop when iOS reports a visit at the gate with an approximate time during taxiing. Where interprets the distance to the gate as movement over a few seconds. Near a border, two fixes inside a region could bracket a visit just outside it. Treating the visit as a timed fix can lead Where to suggest moving that visit into the region. Use the phone's timed location fixes for both calculations, even when those fixes lack speed or altitude. [Plan 02](02-visit-presence.md) uses the resulting flights to decide which visits count.

## The same stop with three inputs

This synthetic example uses minutes from the start of a test journey. The last supported leg ends at minute 130. Fixes at 130, 135 and 140 show a short taxi and a stop. Where can date ground presence to 130 once the fix at 140 supplies enough evidence. A later set of fixes begins at 175. The extra observation at 130 minutes and 10 seconds is already at the position of the 135-minute fix, one kilometre from the 130-minute fix.

| Extra observation | Current first ground / confirmation | Required first ground / confirmation | Required status |
| --- | --- | --- | --- |
| None | 130 / 140 | 130 / 140 | Observed |
| iOS visit | 175 / 185 | **130 / 140** | **Observed** |
| Location fix at the same time and place | 175 / 185 | 175 / 185 | Uncertain |

The current column comes from a [standalone replay](README.md#research-and-evidence). A real fix implying about 360 km/h still contradicts the first stop. The later stop then starts 45 minutes after flight travel, beyond the 30-minute limit.

## One rule for the whole track

Add one internal, exhaustive property on [SampleSource](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationSample.swift), for example `isLocationFix`. Only `.gpsSignificantChange` qualifies, including one-shot fixes stored under that case. Exclude `.gpsVisit`, `.manual` and `.evidenceImplied` even if an imported sample has motion fields. Preserve `isGPS` for provenance, recording and device cutoffs.

Apply the rule at the entrance to [FlightTrajectoryAnalyzer.analyze](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightTrajectoryAnalyzer.swift#L76-L125). A visit cannot take the place of a nearby fix when selecting independent observations, break adjacency between real fixes, or count toward the duration of a stop. The same list feeds cruise, approach, sparse displacement, ground confirmation, endpoint inference, freshness and candidate IDs. Keep existing device grouping and separate legacy track. Keep the analyzer interface and all [thresholds](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/GPSCorrectionPolicy.swift).

In [SampleCorrectionAssessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionAssessment.swift#L160-L205), select eligible fixes for both the proposed border edit and the per-device neighbor list before searching. An intervening visit cannot supply a missing neighbor or block a real one. Preserve time, accuracy, region, conflict, pending-flight and airborne checks. Retain all attribution evidence for reviewing edits.

## Steps

Each step includes its tests and lands as a verified commit. Paths below are relative to [WhereCore](../../Apple/Apps/Where/WhereCore). Follow the [flight](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/AGENTS.md), [correction](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md), [location](../../Apple/Apps/Where/WhereCore/Sources/Location/AGENTS.md) and [fixture](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md) contracts.

1. **Isolate flight evidence.** In `Tests/FlightTrajectoryAnalyzerTests.swift`, start with `FlightTrajectoryFixtures.turningFlight()` through minute 140, removing the 145-minute fix. Append distinct fixes at 175, 180 and 185 at east 1445, north 8 km. Insert each extra sample above at the same coordinates, using the helper's default accuracy. Analyze at 185. Show the visit failure before applying the track rule. Compare each input with its own visit-free baseline, including duplicate visits and reversed order. Insert a visit between the contradictory fixes in the last row. The last row must still fail the early stop.

   Preserve the duplicate, departure and layover tests with actual duplicate fixes. Replace the expectation that a visit becomes airborne with an assertion that a co-located visit stays out of the airborne set. In `FlightTrajectoryGenerator`, generate every required route observation as a fix. Exercise extra visits independently without replacing witnesses or shifting positional assertions in thinning tests. Keep all profiles, default seed counts, reducer, legacy sensorless cases and original recorded JSON. Verify a visit cannot supply missing sparse support, prolong fresh cruise, or complete a two-fix stop. Update the module README and misleading speed guidance on `DaySamples` and `DataIssueInput`.
2. **Apply the rule to borders.** Use `SampleCorrectionAssessmentFixtures.point` in `SampleCorrectionAssessmentTests`. Start with longitudes −0.001, 0.0005 and −0.001 at minutes 0, 5 and 10. Confirm the middle fix alone receives the California proposal. Replace each position in turn with a visit and expect no proposal. Insert an extra visit between the real neighbors and require the original edit IDs and regions. Verify a visit cannot mask a genuine contradictory fix, and document the two-sided check in the README.

## Acceptance and verification

Run from the repository root with [running-tests](../../.agents/skills/running-tests/SKILL.md). Record actual counts and failure seeds.

| Check | Expected result |
| --- | --- |
| R-01, R-02, X-02 — `./test --only WhereCoreTests/FlightTrajectoryAnalyzerTests --only WhereCoreTests/FlightTrajectoryGeneratorTests --only WhereCoreTests/FlightGroundInferenceTests --only WhereCoreTests/FlightDisplacementInferenceTests --only WhereCoreTests/FlightEndpointInferenceTests` | The table holds. Existing ground safety, silence, uncertainty, separate-device and sparse recognition checks pass. No visit appears among inferred endpoints, ground or airborne IDs. |
| R-01, R-03 — `./test --only WhereCoreTests/GPSCorrectionReviewTests --only WhereCoreTests/SampleCorrectionAssessmentTests --only WhereCoreTests/DemoDataBuilderTests` | A conflicting visit cannot change a fix-supported endpoint label. A visit alone cannot supply a label. All five recorded journeys retain arrival expectations. Demo flight remains detectable. Border cases above pass. |
| X-01–X-03 — inspect `git diff origin/main`, run `./swiftformat --lint` and `./test WhereCoreTests` | No raw data, format, identity or threshold changes. Test the existing archive and service paths as well as the new cases. |

## Recovery

If a recorded expectation changes, identify the exact source and role of each changed point before adjusting any assertion. Preserve independent fixes and genuine contradictions. Keep the first verified commit if the border step fails, then resume from the failing case before starting 02. No data repair is required.

## User stories and requirements

[US-01 and US-02](README.md#user-stories) map to [R-01–R-03](README.md#requirements) through the comparison, real-fix controls and border tests. [X-01–X-03](README.md#not-required-and-explicitly-avoided) apply throughout.

## Decisions and revisions

On 2026-12-25 the user extended the flight speed rule to border checks ([Q-01 and Q-03](README.md#questions-and-resolutions)). One source decision covers both. Changing the ground-speed threshold would weaken the real-fix control.

## Progress

- [ ] Verify the flight change and generated coverage.
- [ ] Verify border selection and integration.
- [ ] Reassess, review and publish with the series.

## Execution record

Not started. Planning comparisons are baseline evidence only.

## Resume point

Await an implementation request. Reconcile the checkout and PR feedback, then reproduce the synthetic visit failure in step 1.

## Outcome

Not started.
