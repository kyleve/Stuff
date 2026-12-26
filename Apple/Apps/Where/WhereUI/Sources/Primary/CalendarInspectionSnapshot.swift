#if DEBUG
    import RegionKit
    import SnapshotKit
    import SwiftUI
    import WhereCore

    /// Use the same travel day for the full calendar and each tooltip theme panel.
    @MainActor
    struct CalendarInspectionFixture {
        let report: YearReportModel
        let day: CalendarDay

        init() {
            let report = PreviewSupport.interruptedStayYearReportModel()
            self.report = report
            guard let flight = report.flightHistory.journeys.first else {
                preconditionFailure("Expected the completed flight fixture")
            }
            let day = CalendarDay(from: flight.startedAt, in: report.calendar)
            self.day = day
            report.setEvidenceByDay([day: [
                Evidence(
                    kind: .planeTicket,
                    capturedAt: flight.startedAt,
                    note: nil,
                    contentType: .pdf,
                ),
                Evidence(
                    kind: .email,
                    capturedAt: flight.startedAt,
                    note: nil,
                    contentType: .plainText,
                ),
            ]])
        }

        var month: CalendarMonth {
            guard let year = report.report else {
                preconditionFailure("Travel inspection requires a loaded report")
            }
            do {
                let months = try year.calendarMonths(
                    calendar: report.calendar,
                    referenceDate: report.referenceDate,
                    evidenceDays: report.evidenceDayKeys,
                    flightDays: report.flightDayKeys,
                )
                guard let month = months.first(where: { $0.month == day.month }) else {
                    preconditionFailure("No month contains the selected day")
                }
                return month
            } catch {
                preconditionFailure("Invalid calendar fixture: \(error)")
            }
        }

        func facts(focusedRegion: Region?) -> CalendarDayInspection {
            guard let cell = month.days.first(where: { $0.dayOfMonth == day.day }) else {
                preconditionFailure("No cell contains the selected day")
            }
            return CalendarDayInspection(cell: cell, report: report, focusedRegion: focusedRegion)
        }
    }

    /// Exercise the measured day in the real scrolling calendar and navigation chrome.
    struct CalendarInspectionSnapshot: SnapshotProviding, View {
        private let report: YearReportModel
        @State private var inspection: CalendarInspection

        init() {
            let fixture = CalendarInspectionFixture()
            report = fixture.report
            _inspection = State(initialValue: CalendarInspection(initialSelection: fixture.day))
        }

        var body: some View {
            NavigationStack {
                CalendarContentView(
                    report: report,
                    showsEstimateCard: false,
                    inspection: inspection,
                )
                .navigationTitle(String(localized: .tabYear))
                .navigationBarTitleDisplayMode(.inline)
            }
            .whereTooltipContainer()
        }

        static var snapshots: [SnapshotCase] {
            whereSnapshot(name: "Day", configurations: [.init(device: .iPhone)]) {
                CalendarInspectionSnapshot()
            }
        }
    }

    #Preview("Inspect") {
        CalendarInspectionSnapshot.snapshotPreviews
    }
#endif
