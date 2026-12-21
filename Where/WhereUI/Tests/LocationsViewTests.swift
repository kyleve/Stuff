import AccessibilitySnapshotParser
import BroadwayUI
import RegionKit
import SnapshotKit
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@testable import WhereUI

struct LocationsViewTests {
    @Test func screenCompositionKeepsViewValuesWithinStackBudget() {
        #expect(MemoryLayout<LocationsView.Body>.size < 16384)
    }

    @MainActor
    @Test func returningToASelectedRegionReusesItsOpeningButReselectionGetsFreshZoom() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let navigation = LocationsView.Navigation(report: report)
        navigation.select(region: .california)
        let first = try #require(navigation.calendar)
        first.zoom.mode = .overview

        navigation.compactColumn = .sidebar
        navigation.select(region: .california)
        #expect(navigation.calendar === first)
        #expect(navigation.compactColumn == .detail)

        navigation.toggleSelection(of: .california)
        navigation.select(region: .california)
        let reopened = try #require(navigation.calendar)
        #expect(reopened.id != first.id)
        #expect(reopened.zoom.mode == .detail)
        #expect(first.zoom.mode == .overview)
    }
}

/// These tests resize native navigation in the shared test host window.
@MainActor
@Suite(.serialized)
struct LocationsViewTestsDuo {
    @Test func elsewhereOpensDaysAndReturnsToTheSamePanel() async throws {
        let report = PreviewSupport.elsewhereOnlyYearReportModel()
        let navigation = LocationsView.Navigation(report: report)
        let content = LocationsView(report: report, initialNavigation: navigation)
            .environment(\.scenePhase, .active)
            .whereBroadwayRoot()
            .bScrollRestorationScope()
        try await show(UIHostingController(rootView: content)) { controller in
            let view = try #require(controller.view)
            let label = String(localized: .primaryElsewhere)
            let other = WhereFormat.regionDaysAccessibility(
                region: Region.other.localizedName,
                days: 9,
            )
            @MainActor func row() -> NSObject? {
                HostedAccessibility.objects(in: view).first {
                    $0.accessibilityLabel == label && $0.accessibilityTraits.contains(.button)
                }
            }
            try await waitForHostedState("Collapsed Elsewhere", in: view) { row() != nil }
            let initialFrame = try #require(row()?.accessibilityFrame)
            #expect(report.elsewhere.content(for: report.selectedYear) == nil)
            try await activateHostedButton(label, in: view) { $0 == label }
            try await waitForHostedState("Other card and expanded row", in: view) {
                HostedAccessibility.isVisible(other, in: view) &&
                    row()?.accessibilityValue == WhereFormat.elsewhereValue(
                        days: 9,
                        isExpanded: true,
                    )
            }
            #expect(row()?.accessibilityFrame == initialFrame)
            let sheet = try await openElsewhereDays(in: controller, region: .other)
            #expect(navigation.elsewhereRegion?.region == .other)
            let done = String(localized: .commonDone)
            try await activateHostedButton(done, in: sheet.view) { $0 == done }
            try await waitForHostedState("Return to Elsewhere", in: view) {
                controller.presentedViewController == nil &&
                    navigation.elsewhereRegion == nil && HostedAccessibility.isVisible(
                        other,
                        in: view,
                    )
            }
            try await activateHostedButton(label, in: view) { $0 == label }
            try await waitForHostedState("Closed Elsewhere", in: view) {
                !navigation.isElsewhereExpanded && !HostedAccessibility.isVisible(other, in: view)
            }
            try await activateHostedButton(label, in: view) { $0 == label }
            try await waitForHostedState("Reopened Elsewhere", in: view) {
                HostedAccessibility.isVisible(other, in: view)
            }
            await report.select(year: report.selectedYear - 1)
            try await waitForHostedState("Year without visits", in: view) {
                !navigation.isElsewhereExpanded && row() == nil
            }
        }
    }

    @Test func primaryCardsScrollBehindElsewhereAndFinishAboveIt() async throws {
        let report = PreviewSupport.loadedYearReportModelWithEstimatedTimeHidden()
        let content = LocationsView(report: report)
            .whereBroadwayRoot()
            .bScrollRestorationScope()
        try await show(UIHostingController(rootView: content)) { host in
            let view = try #require(host.view)
            view.frame = CGRect(x: 0, y: 0, width: 390, height: 410)
            view.layoutIfNeeded()
            let label = String(localized: .primaryElsewhere)
            @MainActor func footer() -> CGRect? {
                HostedAccessibility.objects(in: view).first {
                    $0.accessibilityLabel == label && $0.accessibilityTraits.contains(.button)
                }?.accessibilityFrame
            }
            try await waitForHostedState("Elsewhere footer", in: view) { footer() != nil }
            let row = try #require(footer())
            let scroll = try #require(AdaptivePaneTestSupport.descendants(
                of: view,
                matching: UIScrollView.self,
            ).first { $0.window != nil && $0.contentSize.height > $0.bounds.height })
            let viewport = scroll.convert(scroll.bounds, to: nil)
            #expect(viewport.maxY >= row.maxY)

            let bottom = scroll.contentSize.height - scroll.bounds.height
                + scroll.adjustedContentInset.bottom
            scroll.setContentOffset(CGPoint(x: 0, y: bottom), animated: false)
            let last = try #require(report.locationRegions.last).region
            try await waitForHostedState("Last primary card above Elsewhere", in: view) {
                HostedAccessibility.objects(in: view).contains {
                    $0.accessibilityLabel?.hasPrefix("\(last.localizedName):") == true
                        && $0.accessibilityFrame.intersects(viewport)
                        && $0.accessibilityFrame.maxY <= row.minY
                }
            }
            #expect(footer() == row)
        }
    }

    @Test func longElsewherePanelScrollsIndependentlyOfItsCloseButton() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let navigation = LocationsView.Navigation(report: report)
        let content = LocationsView(report: report, initialNavigation: navigation)
            .environment(\.scenePhase, .active)
            .whereBroadwayRoot()
            .bScrollRestorationScope()
        try await show(UIHostingController(rootView: content)) { host in
            let view = try #require(host.view)
            view.frame = CGRect(x: 0, y: 0, width: 390, height: 410)
            view.layoutIfNeeded()
            let label = String(localized: .primaryElsewhere)
            try await activateHostedButton(label, in: view) { $0 == label }
            @MainActor func panel() -> UIScrollView? {
                AdaptivePaneTestSupport.descendants(of: view, matching: UIScrollView.self)
                    .first { $0.window != nil && $0.contentSize.height > $0.bounds.height &&
                        HostedAccessibility.isVisible(
                            WhereFormat.regionDaysAccessibility(
                                region: Region.ontario.localizedName,
                                days: 21,
                            ),
                            in: $0,
                        )
                    }
            }
            try await waitForHostedState("Scrollable region cards", in: view) { panel() != nil }
            let scroll = try #require(panel())
            scroll.setContentOffset(CGPoint(
                x: 0,
                y: scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset
                    .bottom,
            ), animated: false)
            let last = WhereFormat.regionDaysAccessibility(
                region: Region.other.localizedName,
                days: 7,
            )
            try await waitForHostedState("Last region", in: view) {
                HostedAccessibility.isVisible(last, in: view)
            }
            try await activateHostedButton(label, in: view) { $0 == label }
            try await waitForStage("Closed scrolled panel") { !navigation.isElsewhereExpanded }
        }
    }

    @Test func elsewhereCorrectionKeepsItsUnsavedRegionAcrossFolds() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let navigation = LocationsView.Navigation(report: report)
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: report, initialNavigation: navigation)
                .environment(\.scenePhase, .active)
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .innerPortrait)
            try await tapCard(for: .california, in: controller.view)
            try await waitForStage("California calendar selected") {
                navigation.selectedRegion == .california && navigation.compactColumn == .detail
            }
            let label = String(localized: .primaryElsewhere)
            try await activateHostedButton(label, in: controller.view) { $0 == label }
            try await waitForStage("Elsewhere above the selected calendar") {
                navigation.isElsewhereExpanded
            }
            try await activateHostedButton(label, in: controller.view) { $0 == label }
            try await waitForStage("Closing while wide preserves the selected calendar") {
                !navigation.isElsewhereExpanded && navigation.compactColumn == .detail
            }
            try await activateHostedButton(label, in: controller.view) { $0 == label }
            let sheet = try await openElsewhereDays(in: controller, region: .ontario)
            defer { sheet.dismiss(animated: false) }
            let day = try #require(navigation.elsewhereRegion?.days.first)
            let date = day.displayDate.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
            try await activateHostedButton(date, in: sheet.view) { $0.contains(date) }

            // The correction form starts with only Ontario selected. Change another region
            // without saving so a new editor cannot silently replace the draft.
            @MainActor func switches() -> [UISwitch] {
                AdaptivePaneTestSupport.descendants(of: sheet.view, matching: UISwitch.self)
            }
            try await waitForHostedState("Correction form", in: sheet.view) {
                HostedAccessibility.isVisible(String(localized: .relabelTitle), in: sheet.view)
                    && switches().contains { !$0.isOn }
            }
            let toggle = try #require(switches().first { !$0.isOn })
            toggle.setOn(true, animated: false)
            toggle.sendActions(for: .valueChanged)
            @MainActor func canSaveDraft() -> Bool {
                HostedAccessibility.objects(in: sheet.view).contains {
                    $0.accessibilityLabel == String(localized: .manualSave)
                        && $0.accessibilityTraits.contains(.button)
                        && !$0.accessibilityTraits.contains(.notEnabled)
                }
            }
            try await waitForHostedState("Modified correction", in: sheet.view, until: canSaveDraft)
            for pose in [
                SnapshotConfiguration.DuoPose.outerPortrait,
                .innerPortrait,
                .outerPortrait,
            ] {
                try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                #expect(controller.presentedViewController === sheet)
                #expect(canSaveDraft())
                #expect(navigation.selectedRegion == .california)
                #expect(navigation.compactColumn == .sidebar)
            }
        }
    }

    private func openElsewhereDays(
        in controller: UIViewController,
        region: Region,
    ) async throws -> UIViewController {
        try await tapCard(for: region, in: controller.view)
        try await waitForStage("Elsewhere day list") { controller.presentedViewController != nil }
        let sheet = try #require(controller.presentedViewController)
        try await waitForHostedState("Presented day list", in: sheet.view) {
            !sheet.isBeingPresented && sheet.transitionCoordinator == nil &&
                HostedAccessibility.isVisible(region.localizedName, in: sheet.view)
        }
        return sheet
    }

    @Test func expandedScrollViewsResizeAcrossFlatAndFoldedPoses() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: report, initialRegion: .california)
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            @MainActor func measurePanes(
                in pose: SnapshotConfiguration.DuoPose,
                browseEnd: CGFloat,
                detailStart: CGFloat,
            ) async throws {
                try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                try await waitForStage("Locations scroll frames in \(pose)") {
                    let frames = AdaptivePaneTestSupport.descendants(
                        of: controller.view,
                        matching: UIScrollView.self,
                    ).map { $0.convert($0.bounds, to: controller.view) }
                    // Native scroll frames can round a half point to a display pixel.
                    return frames.contains { abs($0.minX) < 0.5 && abs($0.maxX - browseEnd) < 0.5 }
                        && frames.contains {
                            abs($0.minX - detailStart) < 0.5 && abs($0.maxX - pose.size.width) < 0.5
                        }
                }
            }

            let flatWidth = AdaptivePaneTestSupport.multiplePaneStyle.minimumControlsWidth
            let book = SnapshotConfiguration.DuoPose.book
            let fold = try #require(book.reservedRegions.first).frame
            try await measurePanes(
                in: .innerLandscape,
                browseEnd: flatWidth,
                detailStart: flatWidth,
            )
            try await measurePanes(in: book, browseEnd: fold.minX, detailStart: fold.maxX)
            try await measurePanes(
                in: .innerLandscape,
                browseEnd: flatWidth,
                detailStart: flatWidth,
            )

            let tabletop = SnapshotConfiguration.DuoPose.tabletop
            let midpoint = tabletop.size.width / 2
            try await measurePanes(in: tabletop, browseEnd: midpoint, detailStart: midpoint)
            try await measurePanes(in: .innerPortrait, browseEnd: flatWidth, detailStart: flatWidth)
        }
    }

    @Test(arguments: [false, true])
    func calendarUsesLatestSelectionWhenLocationsMounts(initiallySelected: Bool) async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let navigation = LocationsView.Navigation(report: report)
        if initiallySelected {
            navigation.select(region: .california)
        }
        let screen = LocationsView(report: report, initialNavigation: navigation)
        navigation.toggleSelection(of: .california)

        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            screen
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .innerPortrait)
            let emptyTitle = String(localized: .locationsNoRegionTitle)
            let showYear = String(localized: .calendarShowYear)
            try await waitForStage("calendar matches the selection made before mounting") {
                HostedAccessibility.isVisible(emptyTitle, in: controller.view) == initiallySelected
                    && HostedAccessibility
                    .isVisible(showYear, in: controller.view) != initiallySelected
            }
        }
    }

    @Test func mountedCardsSendSelectionToTheCurrentNavigation() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let first = LocationsView.Navigation(report: report)
        let replacement = LocationsView.Navigation(report: report)
        @MainActor func pane(_ navigation: LocationsView.Navigation) -> some View {
            LocationsBrowseFixture(report: report, navigation: navigation).whereBroadwayRoot()
        }
        try await show(UIHostingController(rootView: pane(first))) { host in
            try await tapCard(for: .california, in: host.view)
            #expect(first.selectedRegion == .california)
            host.rootView = pane(replacement)
            host.view.layoutIfNeeded()
            try await tapCard(for: .newYork, in: host.view)
            #expect(first.selectedRegion == .california)
            #expect(replacement.selectedRegion == .newYork)
        }
    }

    @Test func interruptedCardSelectionsShowOnlyTheLastRegionsDays() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        for region in [Region.california, .newYork] {
            report.preferences.setCalendarOverview(true, forKey: .region(region))
        }
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: report)
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .innerPortrait)
            let view = try #require(controller.view)
            let emptyTitle = String(localized: .locationsNoRegionTitle)
            @MainActor func selected(_ region: Region) -> Bool {
                HostedAccessibility.objects(in: view).contains {
                    $0.accessibilityLabel?.hasPrefix("\(region.localizedName):") == true
                        && $0.accessibilityTraits.contains([.button, .selected])
                }
            }
            // May has days in both regions. Its spoken date spans follow the same filter
            // as the colored days, while its heading always lists both regions' totals.
            @MainActor func visibleMayValues() -> [String] {
                let bounds = view.convert(view.bounds, to: nil)
                return HostedAccessibility.objects(in: view).compactMap {
                    guard $0.accessibilityLabel?.hasPrefix("May ") == true,
                          $0.accessibilityFrame.intersects(bounds)
                    else { return nil }
                    return $0.accessibilityValue
                }
            }
            @MainActor func showsMay(for region: Region, excluding other: Region) -> Bool {
                let values = visibleMayValues()
                return !values.isEmpty && values.allSatisfy {
                    $0.contains(region.localizedName) && !$0.contains(other.localizedName)
                }
            }

            try await tapCard(for: .california, in: view)
            try await waitForStage("California days in the visible May grid") {
                selected(.california) && showsMay(for: .california, excluding: .newYork)
            }
            try await tapCard(for: .newYork, in: view)
            // Interrupt the switch as soon as the card responds. Then reopen the region
            // as soon as its selection clears, without waiting for either calendar to settle.
            try await waitForStage("New York card selected") { selected(.newYork) }
            try await tapCard(for: .newYork, in: view)
            try await waitForStage("New York card deselected") { !selected(.newYork) }
            try await tapCard(for: .newYork, in: view)
            try await waitForStage("reopened New York days in the visible May grid") {
                selected(.newYork) && showsMay(for: .newYork, excluding: .california)
            }
            try await tapCard(for: .newYork, in: view)
            try await waitForStage("empty detail without calendar days") {
                HostedAccessibility.isVisible(emptyTitle, in: view) && visibleMayValues().isEmpty
            }
        }
    }

    @Test func reopeningDuringRemovalRestoresAndScrollsTheActiveDetail() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let state = AdaptivePaneHostState()
        let calendar = ScrollPositionCapture()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: report, initialRegion: .california)
                .overlay {
                    ScrollPositionProbe(
                        CalendarContentView.self,
                        role: LocationsView.ScrollRole.calendar,
                        context: CalendarContentView.ScrollContext(
                            region: .california,
                            year: report.selectedYear,
                        ),
                        idType: CalendarPresentationState.Target.self,
                        capture: calendar,
                    )
                }
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .innerPortrait)
            let view = try #require(controller.view)
            @MainActor func visibleMonth(_ name: String) -> Bool {
                let bounds = view.convert(view.bounds, to: nil)
                return HostedAccessibility.objects(in: view).contains {
                    $0.accessibilityLabel?.hasPrefix("\(name) ") == true
                        && $0.accessibilityFrame.intersects(bounds)
                }
            }
            @MainActor func detailScrolls() -> [UIScrollView] {
                AdaptivePaneTestSupport.descendants(of: view, matching: UIScrollView.self).filter {
                    $0.convert($0.bounds, to: view).minX > 0 && $0.contentSize.height > $0.bounds
                        .height
                }
            }
            try await waitForStage("initial July detail") {
                visibleMonth("July") && !visibleMonth("February") && detailScrolls().count == 1
            }
            let original = try #require(detailScrolls().first)
            let position = try #require(calendar.binding)
            let february = CalendarPresentationState.Target.month(CalendarDay(
                year: report.selectedYear,
                month: 2,
                day: 1,
            ))
            position.wrappedValue.scrollTo(id: february, anchor: .bottom)
            try await waitForStage("February before closing California") {
                visibleMonth("February") && !visibleMonth("July")
            }
            try await tapCard(for: .california, in: view)
            try await waitForStage("California card deselected") {
                HostedAccessibility.objects(in: view).contains {
                    $0.accessibilityLabel?.hasPrefix("California:") == true
                        && $0.accessibilityTraits.contains(.button)
                        && !$0.accessibilityTraits.contains(.selected)
                }
            }
            try await tapCard(for: .california, in: view)
            // Wait for the outgoing pane to leave so it cannot satisfy either scroll assertion.
            try await waitForStage("reopened California restores February") {
                let scrolls = detailScrolls()
                return scrolls.count == 1 && scrolls.first !== original
                    && visibleMonth("February") && !visibleMonth("July")
            }
            let july = CalendarPresentationState.Target.month(CalendarDay(
                year: report.selectedYear,
                month: 7,
                day: 1,
            ))
            position.wrappedValue.scrollTo(id: july, anchor: .bottom)
            try await waitForStage("reopened California scrolls to July") {
                visibleMonth("July") && !visibleMonth("February")
            }
        }
    }

    @Test func regionCardsSwitchAndClearTheExpandedCalendar() async throws {
        let world = try await WhereFlyoverWorld.build()
        world.report.preferences.setCalendarOverview(true, forKey: .region(.newYork))
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: world.report)
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            let emptyTitle = String(localized: .locationsNoRegionTitle)
            let showYear = String(localized: .calendarShowYear)
            let showMonths = String(localized: .calendarShowMonths)
            @MainActor func isVisible(_ label: String) -> Bool {
                HostedAccessibility.isVisible(label, in: controller.view)
            }
            @MainActor func calendarTitle(for region: Region) -> String {
                WhereFormat.calendarRegionTitle(region: region, year: world.report.selectedYear)
            }
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .innerPortrait)
            try await waitForStage("empty detail on the open Duo") {
                isVisible(emptyTitle)
            }
            #expect(isVisible(String(localized: .primaryCalendar)) == false)
            #expect(isVisible(showYear) == false)

            let californiaTitle = calendarTitle(for: .california)
            let newYorkTitle = calendarTitle(for: .newYork)
            try await tapCard(for: .california, in: controller.view)
            try await waitForStage("California detail calendar") {
                isVisible(californiaTitle) && isVisible(showYear) && !isVisible(emptyTitle)
            }
            try await tapCard(for: .newYork, in: controller.view)
            try await waitForStage("New York calendar in its saved overview mode") {
                isVisible(newYorkTitle) && isVisible(showMonths) && !isVisible(showYear)
            }
            try await tapCard(for: .newYork, in: controller.view)
            try await waitForStage("empty detail after deselecting New York") {
                isVisible(emptyTitle) && !isVisible(newYorkTitle) && !isVisible(showMonths)
            }
            #expect(world.report.preferences.calendarOverview(forKey: .region(.newYork)) == true)

            try await tapCard(for: .california, in: controller.view)
            try await waitForStage("California detail after reselection") {
                isVisible(californiaTitle) && isVisible(showYear) && !isVisible(emptyTitle)
            }

            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .outerPortrait)
            try await waitForStage("selected region calendar stays open when folded") {
                isVisible(californiaTitle) && isVisible(showYear)
            }
        }
    }

    @Test func estimateCardFollowsVisibleLocationsPanes() async throws {
        let world = try await WhereFlyoverWorld.build()
        let navigation = LocationsView.Navigation(report: world.report)
        navigation.select(region: .california)
        let state = AdaptivePaneHostState()
        let browse = ScrollPositionCapture()
        let calendar = ScrollPositionCapture()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: world.report, initialNavigation: navigation)
                .overlay {
                    ScrollPositionProbe(
                        LocationsCardsView.self,
                        role: LocationsCardsView.ScrollRole.browse,
                        context: world.report.selectedYear,
                        idType: Region.self,
                        capture: browse,
                    )
                    ScrollPositionProbe(
                        CalendarContentView.self,
                        role: LocationsView.ScrollRole.calendar,
                        context: CalendarContentView.ScrollContext(
                            region: .california,
                            year: world.report.selectedYear,
                        ),
                        idType: CalendarPresentationState.Target.self,
                        capture: calendar,
                    )
                }
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .outerPortrait)
            try await waitForStage("folded calendar starts at its estimate") {
                guard let target = calendar.binding?.wrappedValue
                    .viewID(type: CalendarPresentationState.Target.self)
                else { return false }
                if case .estimate = target {
                    return true
                }
                return false
            }
            let estimate = try #require(calendar.binding?.wrappedValue
                .viewID(type: CalendarPresentationState.Target.self))
            try await waitForStage("folded calendar estimate visible") {
                HostedAccessibility.objects(in: controller.view).contains {
                    $0.accessibilityLabel?.hasPrefix("Estimated Time") == true
                        && $0.accessibilityFrame.intersects(controller.view.convert(
                            controller.view.bounds,
                            to: nil,
                        ))
                }
            }
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .innerLandscape)
            try await waitForStage("secondary calendar starts at a month") {
                guard let target = calendar.binding?.wrappedValue
                    .viewID(type: CalendarPresentationState.Target.self)
                else { return false }
                if case .month = target {
                    return true
                }
                return false
            }
            let position = try #require(browse.binding)
            position.wrappedValue.scrollTo(edge: .bottom)
            try await waitForStage("primary estimate visible") {
                HostedAccessibility.objects(in: controller.view).contains {
                    $0.accessibilityLabel?.hasPrefix("Estimated Time") == true
                        && $0.accessibilityFrame.intersects(controller.view.convert(
                            controller.view.bounds,
                            to: nil,
                        ))
                }
            }
            #expect(HostedAccessibility.objects(in: controller.view).count(where: {
                $0.accessibilityLabel?.hasPrefix("Estimated Time") == true
            }) == 1)
            #expect(world.report.showsEstimatedTimeAndPlanning)
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .outerPortrait)
            let detailPosition = try #require(calendar.binding)
            detailPosition.wrappedValue.scrollTo(id: estimate, anchor: .bottom)
            try await waitForStage("calendar estimate available after folding again") {
                HostedAccessibility.objects(in: controller.view).contains {
                    $0.accessibilityLabel?.hasPrefix("Estimated Time") == true
                        && $0.accessibilityFrame.intersects(controller.view.convert(
                            controller.view.bounds,
                            to: nil,
                        ))
                }
            }
        }
    }

    @Test func selectedRegionIsIndicatedOnlyBesideItsCalendar() async throws {
        let world = try await WhereFlyoverWorld.build()
        let navigation = LocationsView.Navigation(report: world.report)
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: world.report, initialNavigation: navigation)
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            navigation.select(region: .california)
            // Returning to browsing retains the selected region for the next unfold.
            navigation.compactColumn = .sidebar
            for pose in [
                SnapshotConfiguration.DuoPose.outerPortrait,
                .innerLandscape,
                .tabletop,
                .outerPortrait,
            ] {
                try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                try await waitForStage("California card after \(pose)") {
                    HostedAccessibility.objects(in: controller.view).contains {
                        $0.accessibilityLabel?.hasPrefix("California:") == true
                            && $0.accessibilityTraits.contains(.button)
                            && $0.accessibilityFrame.intersects(controller.view.convert(
                                controller.view.bounds,
                                to: nil,
                            ))
                            && $0.accessibilityTraits
                            .contains(.selected) == (pose != .outerPortrait)
                    }
                }
                #expect(navigation.selectedRegion == .california)
            }
        }
    }

    @Test func initialBrowsePositionFollowsInsetsUntilARegionIsRestored() async throws {
        let world = try await WhereFlyoverWorld.build()
        let navigation = LocationsView.Navigation(report: world.report)
        let store = BScrollRestorationStore()
        let capture = ScrollPositionCapture()
        let host = UIHostingController(rootView: LocationsBrowseFixture(
            report: world.report,
            navigation: navigation,
        )
        .overlay { ScrollPositionProbe(
            LocationsCardsView.self,
            role: LocationsCardsView.ScrollRole.browse,
            context: world.report.selectedYear,
            idType: Region.self,
            capture: capture,
        ) }
        .bScrollRestorationScope(store)
        .dynamicTypeSize(.accessibility5)
        .whereBroadwayRoot())

        try await show(host) { controller in
            controller.view.frame = CGRect(x: 0, y: 0, width: 466, height: 678)
            controller.traitOverrides.horizontalSizeClass = .compact
            controller.view.layoutIfNeeded()
            @MainActor func currentScroll() -> UIScrollView? {
                AdaptivePaneTestSupport.descendants(
                    of: controller.view,
                    matching: UIScrollView.self,
                )
                .first { $0.window != nil && $0.contentSize.height > $0.bounds.height }
            }
            @MainActor func navigationBarFrame() -> CGRect? {
                AdaptivePaneTestSupport.descendants(
                    of: controller.view,
                    matching: UINavigationBar.self,
                )
                .first { $0.window != nil && $0.bounds.height > 0 }
                .map { $0.convert($0.bounds, to: controller.view) }
            }
            @MainActor func hasAppliedSafeArea(_ scroll: UIScrollView) -> Bool {
                guard let bar = navigationBarFrame() else { return false }
                let viewport = scroll.convert(scroll.bounds, to: controller.view)
                let expectedInset = max(0, bar.maxY - viewport.minY) + scroll.contentInset.top
                return abs(bar.minY - controller.view.safeAreaInsets.top) < 1
                    && abs(scroll.adjustedContentInset.top - expectedInset) < 1
            }
            try await waitForStage("initial navigation and scroll layout") {
                guard let scroll = currentScroll() else { return false }
                return hasAppliedSafeArea(scroll)
                    && abs(scroll.contentOffset.y + scroll.adjustedContentInset.top) < 1
            }
            var scroll = try #require(currentScroll())
            for topInset in [CGFloat(82), 0, 56, 0] {
                let previousInset = scroll.adjustedContentInset.top
                let previousHostInset = controller.view.safeAreaInsets.top
                controller.additionalSafeAreaInsets.top = topInset
                controller.view.setNeedsLayout()
                // Lay out the host whose safe area changed, not only its window.
                controller.view.layoutIfNeeded()
                do {
                    try await waitForStage("host safe area after requested inset \(topInset)") {
                        abs(controller.view.safeAreaInsets.top - previousHostInset) > 1
                    }
                    try await waitForStage(
                        "top anchoring after inset \(previousInset) -> requested \(topInset)",
                    ) {
                        guard let current = currentScroll() else { return false }
                        // The synthetic host's inset change also needs a layout pass in
                        // its embedded navigation controller before child insets converge.
                        var responder: UIResponder? = current
                        while let next = responder, !(next is UIViewController) {
                            responder = next.next
                        }
                        let navigationController = (responder as? UIViewController)?
                            .navigationController
                        navigationController?.view.setNeedsLayout()
                        navigationController?.view.layoutIfNeeded()
                        // Initial navigation layout can change an inset before the requested
                        // safe area reaches the scroll view. Wait for both native frames.
                        return hasAppliedSafeArea(current)
                            && abs(current.adjustedContentInset.top - previousInset) > 1
                            && abs(current.contentOffset.y + current.adjustedContentInset.top) < 1
                    }
                } catch {
                    throw TestHostError(
                        "\(error); requested=\(controller.additionalSafeAreaInsets), hostSafeArea=\(controller.view.safeAreaInsets), bar=\(String(describing: navigationBarFrame())), scrollSafeArea=\(scroll.safeAreaInsets), adjusted=\(scroll.adjustedContentInset), offset=\(scroll.contentOffset), bounds=\(scroll.bounds), content=\(scroll.contentSize), attached=\(scroll.window != nil), current=\(String(describing: currentScroll()))",
                    )
                }
                let current = try #require(currentScroll())
                scroll = current
            }
            let position = try #require(capture.binding)
            position.wrappedValue.scrollTo(id: Region.california, anchor: .top)
            try await waitForStage("browse to California") {
                scroll.contentOffset.y + scroll.adjustedContentInset.top > 100
            }
            #expect(navigation.selectedRegion == nil)
        }
        let restored = UIHostingController(rootView: LocationsBrowseFixture(
            report: world.report,
            navigation: navigation,
        )
        .dynamicTypeSize(.accessibility5).whereBroadwayRoot().bScrollRestorationScope(store))
        try await show(restored) { controller in
            controller.view.frame = CGRect(x: 0, y: 0, width: 466, height: 678)
            controller.view.layoutIfNeeded()
            try await waitForStage("restored California after pane replacement") {
                AdaptivePaneTestSupport.descendants(
                    of: controller.view,
                    matching: UIScrollView.self,
                )
                .contains {
                    $0.contentSize.height > $0.bounds.height && $0.contentOffset.y + $0
                        .adjustedContentInset.top > 100
                }
            }
        }
    }

    @Test func aFlightReviewSheetRemainsMountedAcrossFolds() async throws {
        let world = try await WhereFlyoverWorld.build()
        let report = PreviewSupport.flightYearReportModel(state: .ready)
        _ = try #require(report.liveFlightReview)
        let navigation = LocationsView.Navigation(report: report)
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: report, initialNavigation: navigation)
                .whereEnvironment(.isolated(model: world.model, session: world.session))
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        @MainActor func controllers(_ root: UIViewController) -> [UIViewController] {
            [root] + root.children.flatMap(controllers)
        }
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            try await AdaptivePaneTestSupport.resize(
                controller,
                state: state,
                to: .outerPortrait,
            )
            try await waitForStage("browse stack to mount") {
                controllers(controller).contains { $0 is UINavigationController }
            }
            try await waitForStage("flight banner") {
                HostedAccessibility.objects(in: controller.view)
                    .contains {
                        $0.accessibilityHint == String(localized: .flightStatusOpenReview)
                    }
            }
            let banner = try #require(HostedAccessibility.objects(in: controller.view)
                .first {
                    $0.accessibilityHint == String(localized: .flightStatusOpenReview)
                })
            if let control = banner as? UIControl {
                control.sendActions(for: .touchUpInside)
            } else {
                try #require(banner.accessibilityActivate())
            }
            try await waitForStage("flight review sheet") {
                controller.presentedViewController != nil
            }
            let sheet = try #require(controller.presentedViewController)
            try await waitForStage("flight presentation completes before folding") {
                !sheet.isBeingPresented && sheet.transitionCoordinator == nil
            }
            for pose in [SnapshotConfiguration.DuoPose.innerPortrait, .tabletop, .outerPortrait] {
                try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                #expect(navigation.flightReview != nil)
                #expect(controller.presentedViewController === sheet)
            }
            let done = try #require(HostedAccessibility.objects(in: sheet.view)
                .first { $0.accessibilityLabel == "Done" })
            if let control = done as? UIControl {
                control.sendActions(for: .touchUpInside)
            } else {
                try #require(done.accessibilityActivate())
            }
            try await waitForStage("return from flight review") {
                controller.presentedViewController == nil
            }
        }
    }

    private func tapCard(for region: Region, in view: UIView) async throws {
        try await activateHostedButton(region.localizedName, in: view) {
            $0.hasPrefix("\(region.localizedName):")
        }
    }

    private func waitForStage(_ stage: String, _ predicate: () -> Bool) async throws {
        do { try await waitForAsync(predicate: predicate) }
        catch { throw TestHostError("Locations stage: \(stage): \(error)") }
    }

    @Test func foldingDuringLoadingAndAYearChangeDoesNotRestartOrPublishTheOlderRead() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        let calendar = report.calendar
        try await report.services.journal.addManualDay(
            date: CalendarDay(year: 2024, month: 3, day: 1).startOfDay(in: calendar),
            regions: [.newYork],
            audit: nil,
        )
        try await report.services.journal.addManualDay(
            date: CalendarDay(year: 2026, month: 3, day: 1).startOfDay(in: calendar),
            regions: [.california],
            audit: nil,
        )
        await store.enableFirstSamplesGate()
        let olderRead = Task { await report.select(year: 2024) }
        await store.awaitFirstSamplesCall()
        let navigation = LocationsView.Navigation(report: report)
        navigation.select(region: .california)
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: report, initialNavigation: navigation)
        })
        host.safeAreaRegions = []
        do {
            try await show(host) { controller in
                let readsBeforeFolding = await store.sampleReadCount
                for pose in [
                    SnapshotConfiguration.DuoPose.outerPortrait,
                    .innerPortrait,
                    .tabletop,
                    .outerPortrait,
                ] {
                    try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                    #expect(await store.sampleReadCount == readsBeforeFolding)
                    #expect(report.loadState == .loading)
                }
                await report.select(year: 2026)
                let readsAfterYearChange = await store.sampleReadCount
                for pose in [
                    SnapshotConfiguration.DuoPose.innerLandscape,
                    .tabletop,
                    .outerPortrait,
                ] {
                    try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                    #expect(await store.sampleReadCount == readsAfterYearChange)
                }
                // The selected calendar can appear as soon as the new year is ready,
                // even while the old report is still waiting on the store.
                try await AdaptivePaneTestSupport.resize(
                    controller,
                    state: state,
                    to: .innerPortrait,
                )
                try await waitForStage("selected calendar for the new year") {
                    HostedAccessibility.isVisible(
                        String(localized: .calendarShowYear),
                        in: controller.view,
                    )
                }
                await store.releaseFirstSamplesCall()
                await olderRead.value
                #expect(report.selectedYear == 2026)
                #expect(report.report?.year == 2026)
                #expect(report.report?.totals[.california] == 1)
                #expect(report.report?.totals[.newYork] == nil)
                #expect(report.loadState == .loaded)
                #expect(navigation.selectedRegion == .california)
            }
        } catch {
            await store.releaseFirstSamplesCall()
            await olderRead.value
            throw error
        }
    }
}
