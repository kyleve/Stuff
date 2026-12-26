# 03 · Give Where controls names without losing edits or selections

**Status** · complete. This plan depended on the [Installer pilot](01-installer-pilot.md).
The [shared packages](02-shared-modules.md) and [Where hosts](04-where-composition.md)
could proceed independently. All apply the [same requirements and exclusions](README.md#stories-and-requirements).

## Summary

Where can recreate a row during a search while the user still has unsaved choices.

1. **Keep each named control’s action, tap target and accessibility behavior together.**
2. **Preserve drafts and selections when rows move.** Clearing a region search restores the choices and expanded country.

## A selection that outlives a search

Select a province, search for another one, then clear the search. The first
selection and the country you expanded should still be there. SwiftUI can
remove and recreate a row during that sequence. The [picker](../../Where/WhereUI/Sources/Regions/RegionPickerView.swift)
creates a model for each visit. Its caller retains the draft, so moving
a row into its own file must preserve that shared draft.

That distinction guided changes across WhereUI, from editors and Settings
to examples, widgets and their fixtures. [PR #593](https://github.com/kyleve/Stuff/pull/593)
merged the code. Sizes and test results below describe that migration.
The individual reviews provide the commands and narrower diffs.

## A region keeps its identity when it moves

[RegionPickerRegionRow](../../Where/WhereUI/Sources/Regions/RegionPickerRegionRow.swift)
already represented the whole choice. Its body prepares display values in
five lines and renders a 34-line button. Moving the row intact kept the
animated toggle, full hit area, checkmark, spoken label, value, removal hint,
selected trait and capacity check together. Extracting its label separately
would have obscured which button those details describe.

[RegionPickerContent](../../Where/WhereUI/Sources/Regions/RegionPickerContent.swift)
uses the region itself as the row ID, including when the row moves to the
selected group. The 35-line list has its own file. Its country disclosure
(17 lines), message row (19) and selection message (11) share that file.
Splitting the message reduced the original 26-line row enough to keep it
beside the list.

[Review #596](https://github.com/kyleve/Stuff/pull/596) records 19 passing
[selection tests](../../Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift)
and the [picker image comparison](../../Where/WhereUI/SnapshotTests/RegionPickerViewSnapshotTests.swift).
Hosted cases selected, saved and reopened provinces and exercised search
while a country was expanded.

Region appearance and flight review use the same approach. The
[color button](../../Where/WhereUI/Sources/Regions/RegionColorButton.swift)
took 25 lines and the region Settings overview took 22. Each got its own
file. Emoji and symbol choices stayed in the editor at 11 and 13 lines.
The flight issue list, edited point and save status each got a file. The
[point row](../../Where/WhereUI/Sources/Resolution/FlightReviewPointRow.swift)
kept its selection, input labels and enabled state together.
[Review #605](https://github.com/kyleve/Stuff/pull/605) records passing
selection, map data, resolution and flight tests and images of those screens.

## Present results from a screen that survives the action

During a backup export the row changes from a progress display back to
idle just as the archive becomes available. A presenter attached to the
outgoing row could disappear with it.
[DataSettingsView](../../Where/WhereUI/Sources/Settings/DataSettingsView.swift)
keeps the request, task, share sheet and failure alert outside the reusable
form rows. The export, erase-year and reset buttons stayed beside the
screen at 15, 19 and 18 lines. The screen still coordinates confirmation
and teardown.

Elsewhere in Settings the [typed destination](../../Where/WhereUI/Sources/Settings/SettingsDestinationView.swift)
got a file for its 72-line body. About's version section reached exactly
20 lines. The footer and stamp moved beside their only callers. App icon
selection and appearance controls took 25 and 24 lines, while the nine-line
Set button stayed with its screen. The demo exit and warning link also
stayed intact.

[Review #599](https://github.com/kyleve/Stuff/pull/599) records passing
About, icon and backup tests plus About, license, icon and data images.
[Review #603](https://github.com/kyleve/Stuff/pull/603) covers Settings
search, recording warnings, device layout and the evidence gallery,
including images of focus changes.

## Why privacy confirmation stays native

Someone can leave a dialog open while the diagnostic policy changes.
[DiagnosticPersonalDataToggle](../../Where/WhereUI/Sources/Settings/DiagnosticPersonalDataToggle.swift)
passes the revision displayed when the dialog opened into the confirmation
action. Looking up the latest revision at tap time could approve a different
policy. The toggle keeps the destructive action and Cancel directly inside
the system dialog so the host can expose their roles. The
[Settings contract](../../Where/WhereUI/Sources/Settings/AGENTS.md)
records both constraints.

A mounted simulator check saw both choices. Cancelling preserved revision
2 and all three policy copies. Confirming in a fresh in-memory fixture
advanced it to revision 3 and enabled the expected settings.
[Review #611](https://github.com/kyleve/Stuff/pull/611) also covers the
21-line [device removal control](../../Where/WhereUI/Sources/Settings/DeviceRemovalButton.swift) and its own confirmation, live device
bindings, reminders, alerts and the appearance and privacy images.
System permission prompts were outside that check.

## Editors keep drafts, loading and saves

The planned-stay editor retains the dates, destination, validation and save.
[PlanningRegionButton](../../Where/WhereUI/Sources/Forecasting/PlanningRegionButton.swift)
renders a choice. Forecast artwork can finish loading after a layout change,
so the owner of the loading work stayed in place. The hatch and paper
renderers received names. The two forecast header layouts share
[one text child](../../Where/WhereUI/Sources/Forecasting/LocationForecastHeaderLabel.swift).
[Review #610](https://github.com/kyleve/Stuff/pull/610) records passing
editor, artwork, picker, list and forecast checks.

The manual editor and day relabeling share note and saving sections.
[LoggedDayButton](../../Where/WhereUI/Sources/Manual/LoggedDayButton.swift)
represents the whole selectable day. Evidence and Elsewhere keep loaders,
typed destinations, retry conditions and draft ownership. Day IDs and
accessibility travel with the relevant links.
[Review #612](https://github.com/kyleve/Stuff/pull/612) covers evidence and
day models plus images of Manual Day, Logged Days, Elsewhere, Region Days
and relabeling.

## Galleries and widgets reuse the real renderers

In the share example, the adaptive [list of sources](../../Where/WhereUI/Sources/Settings/FeaturePreviews/Evidence/FeatureShareSourceList.swift)
took 37 lines and [one source](../../Where/WhereUI/Sources/Settings/FeaturePreviews/Evidence/FeatureShareSource.swift)
took exactly 20. Both got files. The four-line icon helper stayed put.
Smaller panels moved beside the gallery. The shared
[marketing action](../../Where/WhereUI/Sources/Settings/FeaturePreviews/Shared/FeatureMarketingActionButton.swift)
keeps the accessible name with the action. Siri examples retain request
and response identity. Recording and privacy examples keep the order in
which content appears and receives focus.

Widget examples put production views inside a shared 24-line device frame.
The Places calendar panel and Lock Screen section each reached 20 lines.
The evidence hero shrank to 16 and lives beside the shared header row.
[Review #617](https://github.com/kyleve/Stuff/pull/617) records gallery
behavior and reference images, including Siri, widgets, Places, Recording,
Privacy & Backups, Estimated Time, personalization and insights.

[Today](../../Where/WhereUI/Sources/Widgets/TodayWidgetView.swift) and
[Year Totals](../../Where/WhereUI/Sources/Widgets/YearTotalsWidgetView.swift)
share a title and empty state while retaining family-specific layouts
and accessible summaries. Ranking and six image suites passed on iPhone
17 in [review #604](https://github.com/kyleve/Stuff/pull/604), including
empty, populated, accessory and compatibility cases. WidgetKit itself
is covered in [plan 04](04-where-composition.md#what-ran-in-system-hosts).

## Developer tools and fixtures keep their own state

The [device lab](../../Where/WhereUI/Sources/Developer/DeviceLayout/DeviceLayoutLabView.swift)
can resize a preview repeatedly without resetting its model. The 45-line
preview handles simulated geometry and the screen still controls loading
and explicit resets. Card Designer keeps its observed configuration,
slider ranges and reset callbacks. The overlay owns presentation.
The 23-line [map legend button](../../Where/WhereUI/Sources/Developer/RegionMapLegendButton.swift)
handles selection and accessibility while the map keeps its camera and
geometry loading. The shared 27-line [launch mode button](../../Where/WhereUI/Sources/Developer/DeveloperLaunchModeButton.swift)
keeps Voice Control phrases with its action. Reviews
[#603](https://github.com/kyleve/Stuff/pull/603) and
[#616](https://github.com/kyleve/Stuff/pull/616) record the device lab,
overlay, editor, export and map checks.

The shared theme option keeps the selected trait. The year menu, date
picker, icon indicator and card keep their original bindings and environment.
Canvas still receives its drawing callbacks. Screen and modifier APIs
remain callable. [Review #607](https://github.com/kyleve/Stuff/pull/607)
covers artwork cancellation, form initialization, year selection and
appearance, onboarding and Locations images.

The searchable picker, nested screen and full-height export fixtures
stay with their tests. The adaptive pane's short measurement callback
and the content root's existing width probes needed no extra wrapper.
[Review #608](https://github.com/kyleve/Stuff/pull/608) records 24 passing
tests across four suites and a [hosted Flyover export](../../Where/WhereUI/SnapshotTests/WhereFlyoverWebExportTests.swift)
with its 1,000-point target. The image comparisons used existing references.
No feature work remains in this plan.
