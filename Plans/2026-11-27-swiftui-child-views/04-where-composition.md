# 04 · Preserve screen state and check the system hosts

**Status** · blocked on a physical iPhone check deferred by the maintainer.
[PR #593](https://github.com/kyleve/Stuff/pull/593) merged the code.
[The device check](#resume-on-a-test-iphone) is the only remaining step. [STU-352](https://linear.app/kve/issue/STU-352)
tracks that check.

This plan followed the [Installer pilot](01-installer-pilot.md) and applies
[the shared requirements and exclusions](README.md#stories-and-requirements)
to Where's top-level screens, launch, onboarding and system hosts. The
[feature plan](03-where-features.md) covers the shared rendering inside
widgets and galleries. The measurements here describe the migration.

## Summary

Changing a fold layout can remove the pane that presented an open review sheet.

1. **Keep navigation, selection and sheets on screens that survive layout changes.**
2. **Verify that “Log today here” saves the day and updates the card.** The code merged, but this check still needs a physical iPhone.

## Which screen survives a fold?

Open a flight review sheet in Locations and change the fold layout. The
list and detail can rearrange underneath the sheet. If the sheet belongs
to a pane that disappears, the review can disappear too. The migration
kept navigation and presentation on the screens that survive these changes.
It also checked the places where iOS presents Where's content itself.

## Your Year keeps one selection across layouts

The screen owns the choice between calendar and timeline. The picker
owns the animation namespace, which lets one selection capsule slide
between the buttons. Each [YearModeButton](../../Where/WhereUI/Sources/Year/YearView.swift)
gets that namespace and a binding to the same choice. The 17-line button
stays beside the 19-line picker with its animation, hit area, matched
geometry and selected accessibility trait.

The [hosted Year test](../../Where/WhereUI/Tests/YearViewTests.swift)
activated both modes across fold layouts. It checked the retained selection,
navigation title and presence of a single navigation controller. Both
Year image tests passed in [review #597](https://github.com/kyleve/Stuff/pull/597).

## Calendar and Locations keep the user's place

The old calendar helper spanned 166 lines. A zoom can change which scroll
position is active while the transition still needs both layouts.
[CalendarContentView](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift)
kept both positions, accessibility focus, zoom state and planning
presentation. The [scroll view](../../Where/WhereUI/Sources/Primary/CalendarScrollView.swift)
took 113 lines and the [overview month button](../../Where/WhereUI/Sources/Primary/CalendarOverviewMonthButton.swift)
took exactly 20. Each got a file. The grid still builds rows eagerly with
stable scroll IDs. Smaller toolbar actions stayed with their parent.

[Review #598](https://github.com/kyleve/Stuff/pull/598) records five passing
suites covering scrolling, accessibility, readiness and zoom, plus calendar
image comparisons.

[LocationsView](../../Where/WhereUI/Sources/Primary/LocationsView.swift)
kept selection, navigation, tilt, the calendar namespace and sheet bindings.
The [region card button](../../Where/WhereUI/Sources/Primary/LocationRegionCardButton.swift)
combines the transition, ranking geometry, hit area and accessibility in
one 61-line body. The compact navigator, content and screen got files at
20, 22 and 31 lines. Smaller state views stayed beside the screen. The
pane container remained visible to its preview and hosted tests.

[Review #600](https://github.com/kyleve/Stuff/pull/600) records nine passing
behavior suites and Locations images. Hosted cases selected and cleared
a pane, restored scroll and kept a flight review sheet open across folds.
Later changes addressed [selection synchronization](https://github.com/kyleve/Stuff/pull/620)
and [pane sizing](https://github.com/kyleve/Stuff/pull/622) separately.

The [timeline](../../Where/WhereUI/Sources/Primary/PresenceTimelineList.swift)
kept scroll position, stable item IDs, planning navigation and its sheet.
A named row chooses the appropriate existing item view. The welcome overlay
keeps its animation and accessibility focus. The welcome model supplies
the dismissal action. [Dismiss](../../Where/WhereUI/Sources/Primary/RegionWelcomeDismissButton.swift)
and [location settings](../../Where/WhereUI/Sources/Primary/LocationSettingsButton.swift)
each have a complete button. [Review #613](https://github.com/kyleve/Stuff/pull/613)
covers timeline, tabs, welcome state and images of cards, timeline and
flight detail.

## Launch and recovery outlive their individual pages

[RootView](../../Where/WhereUI/Sources/RootView.swift) keeps the compatibility
decision outside the active session. [MainTabs](../../Where/WhereUI/Sources/MainTabs.swift)
keeps the scene's report, selection, welcome model and planning destination.
The [onboarding flow](../../Where/WhereUI/Sources/Onboarding/OnboardingView.swift)
retains its draft, file selection and completion across pages. The app's
root factory and launch gates still own their framework responsibilities.

The [removed-device screen](../../Where/WhereUI/Sources/Devices/RemovedDeviceView.swift)
illustrates why searching for helpers alone missed work. It had none of
the qualifying helpers. Its message and Rejoin button became named children
in the same file, at eight and ten lines. Rejoin still asks the lifecycle
owner to tear down the session.

[Review #602](https://github.com/kyleve/Stuff/pull/602) records passing
tab, readiness, compatibility, launch, failure, onboarding and reset tests.
Root, tabs, splash, failure, lockout and both onboarding image suites passed
on iPhone 17. Those checks did not tap Rejoin on an actually removed
installation. The [overview](README.md#implementation-audit) dates the
subsequent changes to onboarding separately.

## What ran in system hosts

[Review #614](https://github.com/kyleve/Stuff/pull/614) covers extensions,
including passing WhereIntents tests and widget images. The host checks
below establish which paths someone actually exercised.

**Photos.** The [share form](../../Where/WhereShareExtension/Sources/ShareEvidenceView.swift)
renders attachment, kind, date and note. The
[controller](../../Where/WhereShareExtension/Sources/ShareViewController.swift)
still completes the extension request. On an iPhone 17 Pro simulator,
sharing a synthetic screenshot and cancelling returned to the Photos
share sheet. A second invocation saved and returned to Photos. The isolated
app-group store contained one image matching the original byte for byte.

**WidgetKit.** The extension keeps the entry, family and
[compatibility choices](../../Where/WhereWidgets/Sources/YearTotalsWidgetContent.swift).
The simulator gallery displayed Today small and Day Counts small and
medium. The medium Day Counts widget also showed its live zero-day state
on the Home Screen.

**RegionViewer.** The [window](../../Where/RegionViewer/Sources/RegionViewerApp.swift)
built for Mac Catalyst. The binary needed macOS 27.2 and the available
Mac ran 27.0. The interaction check therefore ran in the iPhone host on
iOS 27.2. It selected Alabama, reset with Show all, switched from Display
to Tracking and toggled the selection off. No Catalyst interaction was
verified.

## Resume on a test iPhone

The [day-count snippet](../../Where/WhereIntents/Sources/DaysInRegionSnippetIntent.swift)
can reload several times. It only reads the count. Its ten-line
`LogTodayButton` sends the region to [LogDayIntent](../../Where/WhereIntents/Sources/LogDayIntent.swift),
which owns the write. The label, tint and native intent stay together.
Only the current year's card offers the action because logging today
cannot change an earlier year.

The [intent tests](../../Where/WhereIntents/Tests/WhereIntentWriterTests.swift)
can exercise writes with injected services. Only a system invocation
checks that the button reaches the app's registered services through
[App Intents](../../Where/WhereIntents/AGENTS.md#testing). The maintainer
deferred that device check. It is the remaining acceptance step.

1. On a test iPhone, record the build and OS. Choose a region with no entry
   for today so a successful write will visibly change the count.
2. Use Siri or Shortcuts to request that region's count for the current
   year. Note the count and tap **Log today here** on the card.
3. Check that the app recorded today for that region and that the reloaded
   card reflects the change. Record the result here and in
   [STU-352](https://linear.app/kve/issue/STU-352). If invocation, saving
   or reload fails, name the failing step and keep the plan open.
