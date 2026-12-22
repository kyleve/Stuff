import SwiftUI
import WhereCore

/// The selected date belongs to the presenting calendar. Pushing an item
/// carries only its ID so a stale row cannot become the detail's data source.
struct CalendarAttachmentsView: View {
    let day: CalendarDay
    let report: YearReportModel
    @State private var path: [Evidence.ID]
    @Environment(\.dismiss) private var dismiss

    init(day: CalendarDay, report: YearReportModel) {
        self.day = day
        self.report = report
        let items = report.evidenceByDay[day] ?? []
        _path = State(initialValue: items.count == 1 ? items.map(\.id) : [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            CalendarAttachmentRows(day: day, report: report)
                .navigationTitle(WhereFormat.calendarInspectionDay(
                    day,
                    calendar: report.services.evidence.calendar,
                ))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { CloseAttachments(dismiss: dismiss) }
                .navigationDestination(for: Evidence.ID.self) { id in
                    ObservableHostingView {
                        CalendarAttachmentModel(day: day, itemID: id, report: report)
                    } content: { model in
                        CalendarAttachmentDetail(model: model)
                    }
                    .id(id)
                    .toolbar { CloseAttachments(dismiss: dismiss) }
                    .whereScreenBoundary()
                }
        }
        .whereScreenBoundary()
    }
}

private struct CloseAttachments: ToolbarContent {
    let dismiss: DismissAction

    var body: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button(String(localized: .commonDone)) { dismiss() }
        }
    }
}

#if DEBUG
    extension CalendarAttachmentsView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.hosted(
            CalendarAttachmentsView.self,
            title: "Calendar attachments",
            navigationContainer: .none,
            routes: [.push(to: EvidenceDetailView.flyoverID)],
        ) { world in
            CalendarAttachmentsView(
                day: world.report.evidenceDayKeys.min() ?? CalendarDay(
                    from: world.report.referenceDate,
                    in: world.report.services.evidence.calendar,
                ),
                report: world.report,
            )
        }
    }

    #Preview("No remaining items") {
        let report = PreviewSupport.loadedYearReportModel()
        let _ = report.setEvidenceByDay([:])
        CalendarAttachmentsView(
            day: CalendarDay(year: PreviewSupport.year, month: 2, day: 3),
            report: report,
        )
        .whereBroadwayRoot()
    }
#endif
