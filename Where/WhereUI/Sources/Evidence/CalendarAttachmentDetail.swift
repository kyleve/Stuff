import BroadwayCore
import SFSafeSymbols
import SwiftUI
import WhereCore
import WherePresentation

struct CalendarAttachmentDetail: View {
    let model: CalendarAttachmentModel
    @State private var retry = EventTrigger()

    private struct Request: Equatable {
        let revision: YearReportModel.AttachmentRevision?
        let retry: EventTrigger
    }

    var body: some View {
        Group {
            switch model.state {
                case .loading:
                    ProgressView()
                case .unavailable:
                    ContentUnavailableView(
                        String(localized: .evidenceDayUnavailable),
                        systemSymbol: .paperclip,
                    )
                case let .failed(error):
                    ContentUnavailableView {
                        Label(
                            String(localized: .evidenceFailedTitle),
                            systemSymbol: .exclamationmarkIcloud,
                        )
                    } description: {
                        Text(error.localizedDescription)
                    } actions: {
                        Button(String(localized: .commonRetry)) { retry.fire() }
                    }
                case let .loaded(detail, _):
                    EvidenceDetailContent(
                        evidence: detail.evidence,
                        state: .loaded(detail.blob),
                        calendar: model.report.services.evidence.calendar,
                    )
                    .whereScreenRoot()
                    .navigationTitle(detail.evidence.kind.displayName)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task(id: Request(revision: model.report.activeAttachmentRevision, retry: retry)) {
            await model.load()
        }
    }
}

#if DEBUG
    #Preview("Unavailable after deletion") {
        let report = PreviewSupport.loadedYearReportModel()
        let evidence = PreviewSupport.sampleEvidence()[0]
        CalendarAttachmentDetail(model: CalendarAttachmentModel(
            day: CalendarDay(from: evidence.capturedAt, in: report.services.evidence.calendar),
            itemID: evidence.id,
            report: report,
        ))
        .whereBroadwayRoot()
        .task { await report.activate() }
    }
#endif
