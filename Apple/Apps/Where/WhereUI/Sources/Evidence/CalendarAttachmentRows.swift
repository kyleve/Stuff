import SFSafeSymbols
import SwiftUI
import WhereCore

struct CalendarAttachmentRows: View {
    let day: CalendarDay
    let report: YearReportModel

    var body: some View {
        let records = report.evidenceByDay[day] ?? []
        List {
            if let error = report.evidenceError {
                Section {
                    Text(error.localizedDescription)
                    Button(String(localized: .commonRetry)) {
                        Task { await report.refreshEvidenceDayKeys() }
                    }
                }
            }
            ForEach(records) { item in
                NavigationLink(value: item.id) {
                    EvidenceRow(evidence: item, calendar: report.services.evidence.calendar)
                }
            }
        }
        .listStyle(.plain)
        .whereFormRoot()
        .overlay {
            if report.isLoadingEvidence {
                ProgressView()
            } else if records.isEmpty, report.evidenceError == nil {
                ContentUnavailableView(
                    String(localized: .evidenceDayEmpty),
                    systemSymbol: .paperclip,
                )
            }
        }
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.loadedYearReportModel()
        let day = CalendarDay(year: PreviewSupport.year, month: 2, day: 3)
        let _ = report.setEvidenceByDay([day: Array(PreviewSupport.sampleEvidence().prefix(1))])
        CalendarAttachmentRows(day: day, report: report)
            .whereBroadwayRoot()
    }
#endif
