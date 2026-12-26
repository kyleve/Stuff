# 01 — Unit tests and guidance

- Status: complete
- Depends on: none
- [Requirements and exclusions](README.md#outcome-and-requirements) cover R-01, R-02, R-05, X-01 and X-02.

## Summary

Some tests failed on harmless style edits while others passed even when the intended content was missing.

1. **Keep assertions that catch distinct failures.** Remove checks that merely repeat values or prove a view mounted.
2. **Apply the same standard to new tests.** The guidance explains how to judge an assertion by the behavior it protects.

## Which failure would the test catch?

A test called `showsTheLiveDataSourceList` could pass even if About stopped showing the list.
It only asked whether RegionKit supplied any entries. Nearby tests could distinguish an absent attribution report from an empty section, two states that need different messages.
The cleanup removed the list assertion and kept the [attribution checks](../../Where/WhereUI/Tests/AboutSettingsViewTests.swift).

That distinction guided the review of each removal against `2193072f6`. If a test was the only way to catch a particular failure, its useful assertion stayed.

## What changed

| Area | Removed declarations | What the review found |
| --- | ---: | --- |
| Where, Flyover and Periscope stylesheets | 28 | The audit counted 277 assertions that copied authored values. |
| WhereUI mounting | 14 | The tests could pass as soon as a host had a view, even if its content was wrong. |
| About data sources | 1 | The assertion never exercised the screen. |
| Broadway accessibility values | 7 | Ordinary mutation, synthesized equality and hashing supplied the behavior under test. |

The 50 deletions were only part of the change. Six mixed style tests became one [minimum target test](../../Where/WhereUI/Tests/WhereStylesheetTests.swift), bringing the net reduction to **55 declarations**.
It checks that controls including calendar days and flight review actions provide at least 44 points along the relevant dimension.
Adjusting a default above that floor no longer requires changing the test.

Other assertions still exercise calculations, contrast, motion, trait changes, theme inheritance and stylesheet propagation from the public root through the environment.
[Broadway's accessibility tests](../../Shared/Broadway/BroadwayCore/Tests/BAccessibilityTests.swift) still exercise providers, observers and change streams.
The cleanup removed unused helpers and imports and deleted six empty files.

## Why the guidance changed too

A rule that requires a test for every source file can recreate the same weak checks in the next feature.
The [Swift conventions](../../.agents/references/swift-conventions.md#testing) now ask what behavior, compatibility promise or regression an assertion protects.
Equality still matters when it defines a contract, for example when two values must retain the same persisted identity.
A mounted view still matters when an assertion observes something that only happens in a live hierarchy.

The change put styling examples in [Broadway guidance](../../.agents/skills/building-ui/references/broadway.md).
Preview, SnapshotKit, WhereUI and Explore Features guidance allow useful browsing states without requiring a reference for each one.
The test runner guidance explains how to select affected suites. Repository guidance takes precedence over generic test-generation advice. External skill contents stayed intact.

[PR #623](https://github.com/kyleve/Stuff/pull/623) later applied the same reasoning to more defaults.
For example, [lifecycle tests](../../Shared/LifecycleKitUI/Tests/LifecycleContainerTests.swift) now check whether a button behind the splash is actually exposed to accessibility.

## Progress and evidence

Branch commit `7c3a06da1` landed in [#505](https://github.com/kyleve/Stuff/pull/505).
Independent review found no remaining code issue and prompted the clarification about meaningful equality checks.

On Xcode 27.2 and iOS 27.2, `./test` passed **72 tests** with repeated `--only Bundle/Suite` selections.

| Bundle | Suites |
| --- | --- |
| BroadwayCoreTests | BAccessibilityTests, BAccessibilitySettingsProviderTests, BAccessibilityObserverTests, BAccessibilityChangesTests |
| FlyoverTests | FlyoverStylesheetTests |
| PeriscopeToolsTests | PeriscopeStylesheetTests, PeriscopeStylesheetEnvironmentTests |
| InstallerKitUITests | InstallerStylesheetTests |
| WhereUITests | WhereStylesheetTests, WhereStylesheetEnvironmentTests, AboutSettingsViewTests |

The wrapper also passed 29 architecture tests, architecture lint, 17 Flyover web tests, attribution and 16 backup-upgrader regressions.
The original run used log `/private/tmp/stuff-test-reduction-unit.log` and temporary result directory `where-test-e901f1e05db2`.

SwiftFormat lint passed on all six edited Swift files that remained.
`mise exec ruby -- ./sync-agents` and its `--check` passed.
The count stayed at 57 instruction files and 13 owned skills. The longest chain grew from 24,434 to 24,530 bytes against a 28,672-byte limit.
Skill creator's `quick_validate.py` passed for building-ui, running-tests and update-explore-features with temporary PyYAML 6.0.3.

## Resume point

Complete. [Step 02](02-snapshot-phase-one.md) applied the same test selection policy to recorded images.
