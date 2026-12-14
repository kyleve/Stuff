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
        case loaded(EvidenceReader.Detail)
        case unavailable
        case failed(any Error)
    }

    let day: CalendarDay
    let itemID: Evidence.ID
    let report: YearReportModel
    private var result: State = .loading
    private var validated: YearReportModel.AttachmentRevision?

    var state: State {
        guard case let .loaded(detail) = result,
              validated != report.activeAttachmentRevision else { return result }
        // An unrelated write shouldn't reset a zoomed PDF. Once we leave the
        // foreground or the metadata no longer matches, hide the old bytes
        // immediately, even when the new detail read is still in flight.
        guard let current = report.activeAttachmentRevision,
              validated?.lifecycle == current.lifecycle,
              current.year == day.year,
              report.evidenceByDay[day]?.contains(detail.evidence) == true
        else { return .loading }
        return result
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
        if case .failed = state {
            result = .loading
        }

        do {
            let detail = try await report.services.evidence.detail(for: itemID, on: day)
            guard !Task.isCancelled, requestID == request,
                  report.activeAttachmentRevision == revision
            else { return }
            if let detail {
                validated = revision
                result = .loaded(detail)
            } else {
                result = .unavailable
                if report.evidenceByDay[day]?.contains(where: { $0.id == itemID }) == true {
                    await report.reconcileMissingAttachment(at: revision)
                }
            }
        } catch {
            guard !Task.isCancelled, requestID == request,
                  report.activeAttachmentRevision == revision
            else { return }
            result = .failed(error)
            Self.logger.blobLoadFailed(
                evidenceID: .restricted(.identifier, String(describing: itemID)),
                error: .restricted(.errorDetails, error),
            )
        }
    }
}
