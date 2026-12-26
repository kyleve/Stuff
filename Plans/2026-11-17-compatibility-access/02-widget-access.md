# 02 — Compatibility-aware widget access

- Status: complete
- Depends on: [01 · Unified access](01-unified-access.md), delivered in `ddcc4a2f3`.
- [Overview](README.md) · US-02, R-06 and R-09, X-01 and X-02

## Summary

A widget update that finishes after an account switch can expose the previous account’s history.

1. **Keep each calculation tied to its original account.** Switching accounts cannot relabel an old result.
2. **Show history only while Where permits access to that source.**

## What happens when accounts change mid-calculation?

Imagine Where is computing today’s totals when the user switches accounts. The new account publishes its own totals. Then the old calculation finishes. If the app labels that last result with whichever account is signed in now, the widget can show the previous account’s history under a perfectly valid receipt.

The fix has two parts. The writer remembers where the calculation began. The reader checks that Where still permits access to data from that source.

## Keep the origin with the calculation

Before this change, the app wrote an unmarked JSON snapshot. Its publisher could outlive access while the old services finished shutting down. The widget could read the snapshot even after the app had hidden history.

The November 17 review used the verified admission from step 01 to move publisher creation to the point where bootstrap knows which store will produce the totals. Each real publisher keeps that admission. Demo and test setups can use an inert publisher.

Immediately before writing, the [refresher](../../Where/WhereCore/Sources/Widgets/WidgetTimelineRefresher.swift) checks that its admission is still current. Nothing suspends between that check and the write on the main actor. [AppGroupDataAccess](../../Where/WhereCore/Sources/Compatibility/AppGroupDataAccess.swift) checks the receipt and writes the snapshot together with the producing domain and data version. A retired publisher cannot overwrite the replacement’s file, even if the same account returns.

The admission counter is meaningful only inside the app process. The widget needs the parts it can independently check on disk. It keeps using the app’s totals without opening SwiftData, contacting CloudKit or repeating the aggregation.

## Read the receipt twice

Each file is replaced atomically, but the receipt and snapshot can change separately. A single check before the read would miss a withdrawal while the widget was loading the file. The reader therefore requires a verified receipt for this build both before and after loading, and compares the complete receipts. It does this even if the snapshot is absent.

| What the reader finds | What the [provider](../../Where/WhereWidgets/Sources/WhereWidgetProvider.swift) shows |
| --- | --- |
| Same verified receipt both times, with matching snapshot domain and version | The ordinary widget. Existing rules for an older day still apply. |
| Same verified receipt, but no decodable snapshot | Empty content until the app publishes again. This includes legacy JSON and needs no migration. |
| Missing, unreadable, blocked, wrong-version or changed receipt, or a decoded snapshot for another domain or version | [Open Where](../../Where/WhereUI/Sources/Widgets/WidgetCompatibilityView.swift), with no history. |

The last row also explains why a receipt read error cannot be treated like an unreadable cache. The app can recompute missing totals. The widget cannot infer permission.

One other caller surfaced during the first build and independent review. [Today’s Regions](../../Where/WhereIntents/Sources/TodayRegionsIntent.swift) used the same file as a shortcut. It now asks the shared reader after obtaining the required app services. If the cache cannot answer, the intent can still use its existing live report.

## When does a widget actually change?

The [monitor](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift) tells the runtime when access first resolves and when permission changes. The runtime requests a timeline reload, so withdrawal can show Open Where without computing new totals. Publishing a snapshot can also request a reload. Theme publication stays independent, so a blocked widget can still use the selected appearance.

The two reads catch changes visible between them. They cannot turn separate files into a transaction or retract an entry already displayed. WidgetKit schedules the next delivery.

At `e7f6b738b`, the reader still compares whole receipts. The later [share author authorization](01-unified-access.md#what-a-share-draft-must-prove) is now part of that comparison. A change to it during a read can invalidate that read, but widgets do not need permission to author evidence. [WidgetDataAccessTests](../../Where/WhereCore/Tests/WidgetDataAccessTests.swift) exercise the original account change with and without a file, legacy data, mismatched evidence and an obsolete publisher trying to replace newer totals.

## Verification

The reviewed plan was `8a0390d9e`. These results come from the implementation on [PR #495](https://github.com/kyleve/Stuff/pull/495).

| Check | Recorded result |
| --- | --- |
| Rebuilt `./test` selection across nine suites | 47 tests passed for widget access, storage, publishing, presentation, compatibility reloads, Flyover, build configuration and intent reads. |
| Final `WhereCoreTests/WidgetDataAccessTests` rebuild | Four tests passed after extending the interrupted read to include both a present and an absent snapshot. |
| Initial `--record missing` | Nine new references from 12 captures produced the expected recording failures. Inspection found the largest accessibility size (AX5) clipped the title. |
| Final six widget image suites | 40 references and 43 captures passed. Three theme sheets differed in encoding with zero changed pixels. |
| Repository checks | All 30 architecture rule tests and enforcement passed, along with SwiftFormat, SF Symbols, catalog normalization and lint, UI source lint, guidance and whitespace checks. |

The corrected fallback lets the full AX5 title occupy two lines. Fixture backgrounds made light and dark appearances visible during inspection. Reviewers recaptured and examined all nine references across themes and appearances, including home, inline, circular and rectangular layouts. Independent source and visual review found no remaining issue after the intent and title fixes.

The final `./test --snapshots` selection covered WidgetCompatibilityView, TodayWidgetView, YearTotalsWidgetView, TodayInlineAccessoryView, TodayCircularAccessoryView and YearTotalsRectangularAccessoryView. It used `--record never --no-build --no-generate --review --timings`. The captures establish layout in those fixtures. Native rendering and reload delivery still require a device.

## Outcome

[Implementation `ee67c64d7`](https://github.com/kyleve/Stuff/commit/ee67c64d765bbfcdcba74b8a5c1585eb29340e72) landed in the [series merge](README.md#planning-checkpoint). The team posted image evidence and [answered the widget thread](https://github.com/kyleve/Stuff/pull/495#discussion_r4605233370). This step is complete. [Step 03](03-presentation-runtime.md) kept the access callback on the monitor while moving foreground work into the runtime.
