#if DEBUG
    import SnapshotKit
    import SwiftUI
    import WhereCore

    /// One screen per zoom level exercises the real scroll viewport, measured
    /// source and navigation chrome. The component sheets cover the theme matrix.
    struct CalendarInspectionSnapshot: SnapshotProviding, View {
        let mode: CalendarPresentationState.Mode
        private let report: YearReportModel
        @State private var inspection: CalendarInspection

        init(mode: CalendarPresentationState.Mode) {
            self.mode = mode
            let report = PreviewSupport.interruptedStayYearReportModel()
            self.report = report
            guard let flight = report.completedFlights.first else {
                preconditionFailure("Expected the completed flight fixture")
            }
            let day = CalendarDay(from: flight.startedAt, in: report.calendar)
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
            let first = CalendarDay(year: day.year, month: day.month, day: 1)
            _inspection = State(initialValue: CalendarInspection(initialSelection:
                mode == .detail ? .day(day) : .month(first)))
        }

        var body: some View {
            NavigationStack {
                CalendarContentView(
                    report: report,
                    showsEstimateCard: false,
                    inspection: inspection,
                    initialMode: mode,
                )
                .navigationTitle(String(localized: .tabYear))
                .navigationBarTitleDisplayMode(.inline)
            }
            .whereTooltipContainer()
        }

        static var snapshots: [SnapshotCase] {
            whereSnapshot(name: "Day", configurations: [.init(device: .iPhone)]) {
                CalendarInspectionSnapshot(mode: .detail)
            }
            whereSnapshot(name: "Month", configurations: [.init(device: .iPhone)]) {
                CalendarInspectionSnapshot(mode: .overview)
            }
        }
    }

    #Preview("Inspect") {
        CalendarInspectionSnapshot.snapshotPreviews
    }
#endif
