import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@testable import WhereUI

@MainActor
struct PlannedStayDateRowTests {
    @Test func steppingLatestUsesLocalDaysAndStopsAtEarliest() async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        // November 1 spans 25 hours in this time zone.
        let first = CalendarDay(year: 2026, month: 11, day: 1)
        let next = first.adding(days: 1)
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        @Bindable var editor = PlannedStayEditorModel(
            report: report,
            mode: .new(initialRegion: nil),
        )
        editor.departure.earliest = first.startOfDay(in: calendar)
        editor.departure.isFlexible = true

        let boundary = String(localized: .plannedStayEditorLastDay)
        let title = String(localized: .plannedStayEditorLatest)
        let field = String(localized: .plannedStayEditorBoundaryAccessibility(boundary, title))
        let label = String(localized: .plannedStayEditorAdjustDay(field))
        let root = Form {
            PlannedStayDateRow(
                boundaryTitle: boundary,
                title: title,
                selection: $editor.departure.latest,
                earliest: editor.departure.earliest,
            )
        }
        .environment(\.calendar, calendar)
        .environment(\.timeZone, calendar.timeZone)
        .whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            @MainActor func stepper() -> UIStepper? {
                HostedAccessibility.objects(in: host.view).compactMap { $0 as? UIStepper }
                    .first { $0.accessibilityLabel == label }
            }
            @MainActor func shows(_ day: CalendarDay) -> Bool {
                let value = WhereFormat.plannedStayWindow(.init(exact: day), calendar: calendar)
                return HostedAccessibility.objects(in: host.view).contains {
                    $0.accessibilityLabel?.hasPrefix(label) == true && $0
                        .accessibilityValue == value
                }
            }
            try await waitForHostedState("Latest day controls", in: host.view) { stepper() != nil }
            let control = try #require(stepper())
            control.value += control.stepValue
            control.sendActions(for: .valueChanged)
            try await waitForHostedState("Next calendar day", in: host.view) {
                editor.departure.latest == next.startOfDay(in: calendar) && shows(next)
            }
            control.value -= control.stepValue
            control.sendActions(for: .valueChanged)
            try await waitForHostedState("Earliest boundary reached", in: host.view) {
                editor.departure.latest == first.startOfDay(in: calendar) && shows(first)
            }
            control.value -= control.stepValue
            control.sendActions(for: .valueChanged)
            #expect(editor.departure.latest == first.startOfDay(in: calendar))
            #expect(editor.departure.earliest == first.startOfDay(in: calendar))
        }
    }
}
