# 01 — Reuse fixed report values

Every call to `sampleReport()` used to walk forward from January 1, 2026, creating the same 285 days and counting them by region. A caller that wanted the dots on the Locations card also rebuilt the same California and New York coordinates. We could do both jobs once per process. The subtle part was deciding where to stop.

Status: complete. No dependencies. This step covers [R-01, R-03 through R-05 and both exclusions](README.md#outcome-and-requirements).

## Why the calendar stays local

The sample days always use a Gregorian calendar in Los Angeles. The calendar used to resolve the report's Elsewhere history takes the current time zone when the caller asks for details. Caching the entire result would let the first caller choose that time zone for everyone. A later caller could then interpret a date near midnight on the wrong day.

[PreviewSupport](../../Where/WhereUI/Sources/Preview/PreviewSupport.swift) now stores two private constants, `fixedReport` and `fixedRegionLocations`. The public factories kept their signatures. Each request for [YearReportDetails](../../Where/WhereCore/Sources/Reporting/YearReportDetails.swift) creates an `ElsewhereInput` with a fresh calendar. The fixture still owns its models, services and preferences.

The diagram follows one request for details. A caller that only needs the report can stop at `sampleReport()`.

```mermaid
flowchart TD
    subgraph Shared["Once per process in PreviewSupport"]
        Days["Fixed report with days and totals"]
        Points["Fixed California and New York points"]
    end
    subgraph Call["Each call to sampleYearReportDetails()"]
        Report["sampleReport()"]
        Calendar["New calendar in the current time zone"]
        Resolver["ElsewhereInput"]
        Details["YearReportDetails"]
        Report --> Resolver
        Calendar --> Resolver
        Resolver --> Details
    end
    Days --> Report
    Points --> Details
```

This division still holds at `e7f6b738b`. The sample itself has evolved. [PR #563](https://github.com/kyleve/Stuff/pull/563) assigned the 21 days previously shown as Canada to Ontario. The original image comparisons predate that change.

## What the factory timers measured

We ran the old and new code in separate debug simulator processes. Each process consumed three batches of 500 reports and 500 details. Totals include first use. The warm figures are medians for a batch of 500 calls after initialization.

| Factory | Original total | With reuse | Original warm batch | Warm batch with reuse |
| --- | ---: | ---: | ---: | ---: |
| `sampleReport()` | 444.211 ms | 1.479 ms | 141.920 ms | 0.033 ms |
| `sampleYearReportDetails()` | 428.271 ms | 3.443 ms | 143.237 ms | 0.411 ms |
| **All 3,000 calls** | **872.482 ms** | **4.922 ms** | | |

The original calls averaged about 0.29 ms each. That saving matters most when many tests repeat the same setup in one process. The first caller still pays to construct the data.

The logging architecture check rejected the first probe before tests ran. We switched to typed Periscope spans, made the public span names explicitly `Sendable` and collected results in the test. The successful baseline used `bc02a4595` plus those probes. The same temporary test also built five fresh worlds per process for [plan 02](02-demo-seed-inputs.md). We removed all instrumentation before checking the retained change.

## Did the same images still pass?

The two unit suites passed all 33 tests. We then repeated the five artwork suites from [PR #515](https://github.com/kyleve/Stuff/pull/515). All five tests and 63 captures passed without retries.

```sh
./test --no-generate --skip-host-tests \
  --only WhereUITests/YearReportModelTests \
  --only WhereUITests/WhereFlyoverWorldTests

./test --no-generate --skip-host-tests --timings --review --record never \
  --only WhereUISnapshotTests/AppearanceSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/LocationForecastSummarySnapshotTests \
  --only WhereUISnapshotTests/LocationForecastPanelSnapshotTests \
  --only WhereUISnapshotTests/LocationsBackgroundSnapshotTests \
  --only WhereUISnapshotTests/RegionWelcomeCardSnapshotTests
```

Names, dimensions, sizing, pixel counts and tile counts matched. All 19 emitted pixel diagnostics matched the earlier run. Three diagnostics that had previously reported zero differing pixels were absent. We kept the same references, thresholds and readiness rules.

Capture time moved from 37.319 to 37.301 seconds. Factory preparation happens outside that timer, so the 18 ms difference tells us little about the effect on a whole suite. [Plan 02](02-demo-seed-inputs.md#checks-on-the-code-we-kept) records the wider image run and repository checks.

## Resume point

Complete. Independent review checked the change against the original plan at `5ada50bbc`, including the timing arithmetic and fresh calendar. [PR #516](https://github.com/kyleve/Stuff/pull/516) merged the change. The [delivery record](README.md#review-and-delivery) connects the tested revision to the final checks.
