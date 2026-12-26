# 04. Seed demo lifecycle tests in early January

Status: complete. [PR 553](https://github.com/kyleve/Stuff/pull/553) merged as `3d33d33f6` ([STU-340](https://linear.app/kve/issue/STU-340)). The owner selected this change on November 20. Both sides of the comparison already included [plan 01's journal batch](01-demo-journal-batch.md).

## Summary

Demo lifecycle tests grew slower every month as they generated more of the current year.

1. **Give eleven tests a fixed January 1 clock.** The demo can still advance to January 2 to include a missing day.
2. **Keep a separate store for each test so a leak into real history remains detectable.**

## How the date affected a log test

A [test that checks whether demo logs leak into the real store](../../Where/WhereUI/Tests/DemoModeTests.swift) used to get slower as the year went on. The demo builds a history from January 1 through the model's current date. By November, even a test that only needed two isolated stores paid to generate nearly a year of travel.

## Why January 1 works

Eleven tests of permissions, lifecycle, compatibility and log routing needed a populated demo with its own store (US-04 and R-04). Sharing one store would compromise those isolation checks. Each test still creates its own demo through production services.

[The clock helper](../../Where/WhereUI/Tests/Support/EarlyJanuaryDemoDate.swift) supplies noon on January 1, 2026 in the same local calendar that groups production days. The [standard demo](../../Where/WhereCore/Sources/Demo/DemoDataBuilder.swift) needs a missing day, so it advances the reference date to January 2. That gives the test enough history at a predictable cost.

X-04 limited the change to the existing test clock injection points. Tests that inspect report contents kept their dates. The builder still checks every issue combination in January and October.

## How much time did the shorter history save?

After journal batching, the eleven cases still took a combined 11.207 seconds in the [CI baseline](https://app.circleci.com/workflow/865a46d1-c504-4ec7-9956-50af96876b4b/job/8c138db7-cde0-41c7-8b4b-28b79719cf1a). Four unprofiled runs on one iPhone 17 simulator with iOS and Xcode 27.2 passed all 90 selected tests.

| Clock | Sum of the eleven case times in each local run |
| --- | ---: |
| Actual November date | 9.457, 8.731 s |
| Fixed January date | 0.757, 0.682 s |

The mean saving was **8.375 seconds** of combined case time. The difference depends on the comparison date. A run on January 1 would have little to gain.

## What the original selection covered

Independent review compared `a6d14b004` with `9dd17d9b5`, traced the clock through the builder and checked the eleven cases against the fresh simulator log. The following selection passed all 29 WhereUI tests and 12 builder tests on that simulator. The changed cases totaled 0.778 seconds. SwiftFormat lint passed for the four changed Swift files.

```sh
./test --no-generate \
  --only WhereUITests/DemoModeTests \
  --only WhereUITests/DemoModeEnvironmentTests \
  --only WhereUITests/WhereCompatibilityModelTests \
  --only WhereCoreTests/DemoDataBuilderTests
```

The environment coverage moved after the merge. Since `f2a197cb6`, [DemoModeEnvironmentTests](../../Where/WhereUI/Tests/DemoModeEnvironmentTests.swift) only checks the default environment. To cover the injected clock in the environment today, include [WhereEnvironmentTests](../../Where/WhereUI/Tests/WhereEnvironmentTests.swift), which builds models through [WhereEnvironmentTestSupport](../../Where/WhereUI/Tests/Support/WhereEnvironmentTestSupport.swift).
