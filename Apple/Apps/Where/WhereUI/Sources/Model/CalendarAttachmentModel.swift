import Foundation
import Observation
import PeriscopeCore
import WhereCore

/// A calendar destination owns a date and an ID. The stored metadata and
/// preview are only safe to show together after the same snapshot succeeds.
@Observable
@MainActor
final class CalendarAttachmentModel {
    enum State {
        case loading
        case loaded(EvidenceReader.Detail, revision: YearReportModel.AttachmentRevision)
        case unavailable
        case failed(any Error)
    }

    let day: CalendarDay
    let itemID: Evidence.ID
    let report: YearReportModel
    private var storedState: State = .loading

    var state: State {
        switch storedState {
            case .loading, .unavailable, .failed:
                return storedState
            case let .loaded(detail, revision):
                guard let current = report.activeAttachmentRevision else { return .loading }
                if current == revision {
                    return storedState
                }
                // An unrelated write shouldn't reset a zoomed PDF. Keep the file
                // during revalidation only while its metadata still matches.
                guard current.lifecycle == revision.lifecycle,
                      current.year == day.year,
                      report.evidenceByDay[day]?.contains(detail.evidence) == true
                else { return .loading }
                return storedState
        }
    }

    @ObservationIgnored private var requestID = UUID()
    private static let logger = WhereLog.evidence(EvidenceDetailModelLog.self)

    init(day: CalendarDay, itemID: Evidence.ID, report: YearReportModel) {
        self.day = day
        self.itemID = itemID
        self.report = report
    }

    func load() async {
        guard let revision = report.activeAttachmentRevision,
              revision.year == day.year else { return }
        let request = UUID()
        requestID = request
        switch storedState {
            case .failed: storedState = .loading
            case .loading, .loaded, .unavailable: break
        }

        let result: Result<EvidenceReader.Detail?, any Error>
        do {
            result = try await .success(report.services.evidence.detail(for: itemID, on: day))
        } catch {
            result = .failure(error)
        }
        guard !Task.isCancelled, requestID == request,
              report.activeAttachmentRevision == revision
        else { return }
        switch result {
            case let .success(.some(detail)):
                storedState = .loaded(detail, revision: revision)
            case .success(nil):
                storedState = .unavailable
                if report.evidenceByDay[day]?.contains(where: { $0.id == itemID }) == true {
                    await report.reconcileMissingAttachment(at: revision)
                }
            case let .failure(error):
                storedState = .failed(error)
                Self.logger.blobLoadFailed(
                    evidenceID: .restricted(.identifier, String(describing: itemID)),
                    error: .restricted(.errorDetails, error),
                )
        }
    }
}
