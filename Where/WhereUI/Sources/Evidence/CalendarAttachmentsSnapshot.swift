#if DEBUG
    import SnapshotKit
    import SwiftUI
    import WhereCore

    extension CalendarAttachmentsView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            whereSnapshot(name: "TicketAndNote", configurations: [.init(device: .iPhone)]) {
                savedItems()
            }
        }

        private static func savedItems() -> CalendarAttachmentsView {
            let report = PreviewSupport.loadedYearReportModel()
            let day = CalendarDay(year: PreviewSupport.year, month: 2, day: 3)
            // Anchor both capture times in the report's zone on every simulator.
            let morning = day.startOfDay(in: report.services.evidence.calendar)
                .addingTimeInterval(10 * 60 * 60)
            let ticket = PreviewSupport.sampleEvidence()[0]
            report.setEvidenceByDay([day: [
                Evidence(
                    kind: ticket.kind,
                    capturedAt: morning,
                    note: ticket.note,
                    contentType: ticket.contentType,
                ),
                Evidence(
                    kind: .other("Travel note"),
                    capturedAt: morning.addingTimeInterval(15 * 60),
                    note: "Take the AirTrain from Terminal 4 to Jamaica Station.",
                    contentType: .plainText,
                ),
            ]])
            return CalendarAttachmentsView(day: day, report: report)
        }
    }

    #Preview("Saved items for one day") {
        CalendarAttachmentsView.snapshotPreviews
    }
#endif
