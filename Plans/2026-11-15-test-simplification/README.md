# Test simplification

Suppose a designer makes a button larger. A test that copied its old height would fail.
A test for the minimum tap target would accept that edit and still catch a button that became too small.
The same problem showed up in image review. A change to a shared card could require reviewing the same pixels on several screens, in every appearance, on two devices.

[PR #505](https://github.com/kyleve/Stuff/pull/505) removed 57 unit-test declarations and 65 reference images.
It also changed the guidance that had encouraged those tests. The useful question for a new test is which failure someone would miss without it.

## Planning checkpoint

Kyle approved the unit cleanup, both image passes, guidance changes and assessment of the remaining candidates on November 15, 2026.
He later requested integration with the updated guidance on `main`.
All three steps on `codex/test-maintenance-reduction` landed together in [`6676b36bc`](https://github.com/kyleve/Stuff/commit/6676b36bcd7a6dac1d0f7c72784b1d44b7c7f742).
No implementation or PR review remains in this series.

The December 2 documentation review compared that merge with its parent and checked subsequent coverage through `e7f6b738b`.
The test runs below come from the original work. Linear owns [STU-332](https://linear.app/kve/issue/STU-332/reduce-low-value-tests-and-automatic-snapshot-matrix-growth) and the [separate findings](#related-work-and-delivery). This review did not check their live states.

## Outcome and requirements

**US-01.** A maintainer should be able to change a design once, review the places where it can fail differently, and trust the remaining checks to catch regressions.

| ID | What the change had to preserve or improve | Where it landed |
| --- | --- | --- |
| R-01 | Remove copied defaults and weak assertions while keeping behavior and regression checks. | [01](01-unit-tests-and-guidance.md) |
| R-02 | Let a source file, style value or preview state exist without a matching test. | [01](01-unit-tests-and-guidance.md) |
| R-03 | Account for 29 image removals and verify exactly which cases still ran. | [02](02-snapshot-phase-one.md) |
| R-04 | Remove 32 repeated tablet images and assess the other candidates individually. | [03](03-snapshot-phase-two.md) |
| R-05 | Preserve app behavior, useful previews, capture fidelity and checks for distinct failures. | All three steps |

**X-01.** Shipping behavior, comparison tolerances, external skill contents and the toolchain were outside the cleanup.
**X-02.** There was no deletion quota. The audit ruled out blanket removal of accessibility coverage and replacement assertions that simply copied the implementation.

## Evidence and decisions

The November 15 review started from `2193072f6a1c988f797c77c14c3b6cf0923d8ca0`.
It found 277 assertions in 28 tests that repeated stylesheet values.
Other tests in the same suites checked calculations, contrast or how a mounted view responds to changing traits.
Deleting entire suites would have lost those checks.

A number in a test can also record a real failure. SwiftUI copies view values during updates.
Large bodies had exhausted the device stack in [#327](https://github.com/kyleve/Stuff/pull/327) and [#409](https://github.com/kyleve/Stuff/pull/409).
That is why the [16 KiB body checks](../../Where/WhereUI/Tests/LocationsViewTests.swift) survived.
The audit also protected cancellation, selection across folds, persisted identities, backup integrity, privacy filtering and renderer correctness.

Earlier work in [#436](https://github.com/kyleve/Stuff/pull/436) and [#438](https://github.com/kyleve/Stuff/pull/438) had already narrowed Calendar, Timeline, flight detail and gallery coverage.
This pass concentrated on repeated screen compositions and tablet variants.

## Execution order and horizon

1. [Unit tests and guidance](01-unit-tests-and-guidance.md) removed 55 declarations and changed how the repository chooses tests.
2. [Snapshot phase one](02-snapshot-phase-one.md) removed 29 images. Review exposed two ways that a passing capture can hide a broken preview.
3. [Snapshot phase two](03-snapshot-phase-two.md) removed 36 images and two viewer tests. Inspecting the expanded flight row justified four more image removals than originally proposed.

## Delivered result

Two sets of totals appear in the original records because [#504](https://github.com/kyleve/Stuff/pull/504) added Device Layout Lab coverage during review.
Read each pair of rows together. Both comparisons give the same reduction.

| Revision | Unit declarations | Reference PNGs | Panels |
| --- | ---: | ---: | ---: |
| Original audit, `2193072f6` | 3,030 | 954 | 1,011 |
| After step 03 on that base, `6f2bc86e9` | 2,973 | 889 | 946 |
| Parent of the merge, `15195ab9c` | 3,032 | 958 | 1,015 |
| Merged #505, `6676b36bc` | 2,975 | 893 | 950 |

Each revision had 76 snapshot test declarations. A single test can capture many cases.
A single PNG can also contain two panels, as 57 files did here.
Declaration counts exclude parameter expansion. The reference inventory excludes render probes that have no saved image.

The merge deleted 101,888,066 bytes (97.2 MiB) of full image data. All 893 surviving paths kept identical Git LFS pointers.
The later tree at `e7f6b738b` contains 975 reference PNGs under `__Snapshots__`. The original totals describe this change alone.
The runs for #505 did not measure runtime savings.

## Plan review

The [original review record](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-15-test-simplification) includes the exact suite selections and the commands used to check formatting and repository guidance.

The original review mapped requirements to source, earlier failures and exact reference names.
Each step received independent review. The team corrected the two preview issues found in step 02 before publication.

The three focused unit selections passed 72, 15 and 23 tests on Xcode 27.2 and iOS 27.2. They overlap.
With recording disabled, the image runs exercised 219 distinct retained references and repeated all 61 MainTabs captures after the preview fix.
The Locations navigation and inset probes passed too. The numbered records give the selections and supporting checks.

The recorded checks did not include the entire local suite, rendered Xcode previews or physical devices.
The [PR checks](https://github.com/kyleve/Stuff/pull/505/checks) carry the CI history.

## Main integration — 2026-11-15

The branch incorporated `15195ab9c8abfbf61f5619ecdd6e680887487211` at `dc3f6e667`.
[PR #507](https://github.com/kyleve/Stuff/pull/507) had shortened skill entry points and moved details into references loaded as needed.
The integration kept the concise PeriscopeTools contract and put image selection in the new [snapshot validation reference](../../.agents/skills/running-tests/references/snapshots.md).
These resolved the two conflicts. The root still directs authors to the testing policy.
The obsolete local `simple-english` installation moved outside the checkout and `./sync-agents` removed its Claude link, following #507.

At that integration commit the Swift and PNG changes relative to the new base matched the reviewed changes through `6f2bc86e9`.
The incoming Device Layout Lab cases got a separate run.

```sh
./test --record never --timings \
  --only WhereUITests/DeviceLayoutLabViewTests \
  --only WhereUISnapshotTests/DeviceLayoutLabViewSnapshotTests
```

Three unit tests and two snapshot tests passed. Nine comparisons covered eight references because the light phone image needed the built-in settling retry.
The wrapper's architecture, Flyover, attribution and backup checks passed. No images were recorded.

Guidance synchronization, validation of eight changed owned skills, SwiftFormat on the two incoming Swift files and diff checks passed.
The inventory then contained 57 instruction files and 13 owned skills. Its largest chain used 23,734 of 28,672 bytes.
The root contract used 5,611 bytes and the running-tests entry point used 3,388.

### Two further test fixes landed before merge

The final branch tree at `63d9f2dd9` matches the squash merge. It differs from the integration commit in two files.
Neither fix changed the inventory.

The [Locations test](../../Where/WhereUI/Tests/LocationsViewTests.swift) could mistake initial navigation layout for the requested safe-area change.
Branch commit `6ddf45116` waited for the bar and adjusted scroll inset to agree with the host before checking the top anchor.
The focused test and all 677 WhereUI tests passed with zero skips or failures. The intermittent CI ordering did not recur locally.
Formatting, architecture, host checks and review passed.

The [command interruption fixture](../../Tools/Tests/test_xcode_command_contracts.py) exposed a child process ID before the file or signal handler was ready.
Branch commit `63d9f2dd9` installed handlers first and published complete files by rename.
A controlled pause reproduced the closed-pipe failure before the fix and passed afterward.
All 494 Python tool tests, Ruff, formatting and review passed.

## Contract map

| Decision | Guidance to consult |
| --- | --- |
| Which behavior merits a test, including asynchronous changes | [Swift testing conventions](../../.agents/references/swift-conventions.md#testing) |
| Which cases to capture, how previews load and how names stay stable | [SnapshotKit](../../Shared/SnapshotKit/AGENTS.md) |
| When a capture is ready and how each panel is compared | [SnapshotKitTesting](../../Shared/SnapshotKitTesting/AGENTS.md) |
| Where themes, full content, root propagation and Flyover belong | [WhereUI tests](../../Where/WhereUI/Tests/AGENTS.md) |
| Which pane owns navigation, selection and insets across folds | [Primary](../../Where/WhereUI/Sources/Primary/AGENTS.md) and [Year](../../Where/WhereUI/Sources/Year/AGENTS.md) |
| Which failure and cached-data states the updater owns | [InstallerKitUI](../../Shared/InstallerKitUI/AGENTS.md) |
| Where repository guidance belongs and how its size is checked | [Agent guidance](../../.agents/AGENTS.md) |

## Questions and resolutions

Kyle's November 15 audit discussion and approval settled all three questions. None blocks further work.

| ID | Status | Decision |
| --- | --- | --- |
| Q-01 | closed | Judge all steps by the maintenance they remove. No runtime target was required. |
| Q-02 | closed | Steps 02 and 03 may use representative images wherever repeated combinations cover the same risk. |
| Q-03 | closed | The request to proceed covered both image passes, unit cleanup, guidance and further changes supported by the audit. |

## Related work and delivery

[STU-332](https://linear.app/kve/issue/STU-332/reduce-low-value-tests-and-automatic-snapshot-matrix-growth) was In Review at handoff. The merged PR establishes delivery.
Three separate questions survived that review.

- [STU-20](https://linear.app/kve/issue/STU-20) records the Inspector search field instability. Removing the intermittent dark comparison left its cause unresolved.
- [STU-246](https://linear.app/kve/issue/STU-246) covers the missing Manual Day range example. The [named cases](../../Where/WhereUI/Sources/Manual/ManualDayView.swift) still omit it at `e7f6b738b`.
- [STU-49](https://linear.app/kve/issue/STU-49) records the other Periscope mounting checks. [Step 03](03-snapshot-phase-two.md) explains which cases remained and how later Settings coverage changed.
