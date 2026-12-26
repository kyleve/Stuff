import Foundation
import Observation
import PeriscopeCore
import RegionKit
import WhereCore

/// Keeps the selected day open as the scene accepts new reviews and journeys.
@MainActor
@Observable
final class FlightReviewModel {
    enum RefreshReason: Equatable {
        case stale
        case pointApplied
    }

    enum SaveState: Equatable {
        case idle
        case applying
        case refreshing(RefreshReason)
        case refreshed
        case failed(String)
        case applied
        case pointApplied
    }

    private var presentation: FlightReviewPresentation?
    private var receivedRevision: UUID?
    var review: GPSCorrectionReview? {
        presentation?.review
    }

    var journeys: [FlightJourney] {
        presentation?.journeys ?? []
    }

    private(set) var saveState = SaveState.idle
    private(set) var pointConfirmation: FlightPointCorrection?
    let reviewID: DataIssueID
    let initialDay: DayPresence
    private let report: YearReportModel
    private static let logger = WhereLog.session(ResolveModelLog.self)

    convenience init(review: GPSCorrectionReview, report: YearReportModel) {
        if let scan = report.dataIssueScan, scan.reviews.contains(review) {
            self.init(review: review, journeys: scan.journeys(for: review), report: report)
        } else {
            self.init(
                review: review,
                journeys: review.flights.map(FlightJourney.init),
                report: report,
            )
        }
    }

    init(review: GPSCorrectionReview, journeys: [FlightJourney], report: YearReportModel) {
        presentation = Self.prepare(review, journeys: journeys)
        // Resolve may already have removed a dismissed proposal. Replaying the
        // scene's same revision on mount would briefly restore the old edits.
        if let scan = report.dataIssueScan,
           let previous = scan.reviews.first(where: { $0.id == review.id }),
           previous.proposal != nil, previous.dismissingProposal() == review
        {
            receivedRevision = scan.revision
        }
        reviewID = review.id
        initialDay = review.day
        self.report = report
    }

    var canApply: Bool {
        review?.proposal != nil && canEditPoints
    }

    var refreshError: String? {
        report.dataIssueScanError
    }

    var showsRecordingDevices: Bool {
        let current = FlightAssessment.RecordingSource
            .device(report.services.recording.currentDevice.id)
        return presentation?.recordingSources.contains { $0 != current } == true
    }

    var showsIndividualEvidence: Bool {
        showsRecordingDevices || journeys.count > 1
    }

    func deviceLabel(for point: SampleCorrectionPoint) -> String? {
        showsRecordingDevices ? report.flightDeviceLabel(point.recordingSource) : nil
    }

    var editedSources: [FlightAssessment.RecordingSource] {
        guard showsRecordingDevices else { return [] }
        return presentation?.editedSources ?? []
    }

    func deviceLabel(for source: FlightAssessment.RecordingSource) -> String {
        report.flightDeviceLabel(source)
    }

    var mapData: RecordedMapData {
        presentation?.map ?? .empty
    }

    var editedPoints: [SampleCorrectionPoint] {
        presentation?.editedPoints ?? []
    }

    var recordedPoints: [FlightReviewPresentation.Point] {
        presentation?.recordedPoints ?? []
    }

    var canEditPoints: Bool {
        guard report.selectedYear == initialDay.day.year, review != nil else { return false }
        switch saveState {
            case .applying, .refreshing, .applied: return false
            case .idle, .refreshed, .failed, .pointApplied: return true
        }
    }

    var isConfirmingPointCorrection: Bool {
        get { pointConfirmation != nil }
        set {
            if !newValue {
                pointConfirmation = nil
            }
        }
    }

    func selectPointCorrection(_ correction: FlightPointCorrection) {
        guard canEditPoints, review?.pointCorrections.contains(correction) == true else { return }
        pointConfirmation = correction
    }

    func inferredExplanation(for sampleID: LocationSample.ID) -> String? {
        presentation?.inferredEndpoints[sampleID].map {
            FlightReviewPresentation.Point.Evidence.inferred($0).explanation
        }
    }

    func replacementDescription(for sampleID: LocationSample.ID) -> String {
        guard let regions = presentation?.replacements[sampleID] else {
            return String(localized: .flightReviewUnchanged)
        }
        if regions.isEmpty {
            return String(localized: .flightReviewExcluded)
        }
        return regions.map(\.localizedName).sorted().joined(separator: ", ")
    }

    func receive(_ scan: DataIssueScanResult?) {
        guard saveState != .applied else { return }
        guard report.selectedYear == initialDay.day.year else {
            pointConfirmation = nil
            presentation = nil
            receivedRevision = nil
            if saveState != .applying {
                saveState = .refreshed
            }
            return
        }
        guard let scan else { return }
        let updated = scan.reviews.first { $0.id == reviewID }
        let isNewScan = scan.revision != receivedRevision
        // Optimistic dismissal can remove the proposal without a new scan. It
        // must neither restore old edits nor satisfy a pending forced refresh.
        guard isNewScan || (review?.proposal != nil && updated?.proposal == nil) else { return }
        receivedRevision = scan.revision
        let groups = updated.map { scan.journeys(for: $0) } ?? []
        let changed = updated != review || Set(groups) != Set(journeys)
        if changed {
            pointConfirmation = nil
            presentation = updated.map { Self.prepare($0, journeys: groups) }
        }
        switch saveState {
            case let .refreshing(reason):
                guard isNewScan else { return }
                saveState = switch reason {
                    case .stale: .refreshed
                    case .pointApplied: .pointApplied
                }
            case .applying, .applied: break
            case .idle, .refreshed, .failed, .pointApplied:
                if changed {
                    saveState = .refreshed
                }
        }
    }

    func apply() async {
        guard canApply, let proposal = review?.proposal else { return }
        await save(.proposal(proposal))
    }

    func applyPointCorrection(_ correction: FlightPointCorrection) async {
        guard canEditPoints, correction.day == initialDay.day,
              review?.pointCorrections.contains(correction) == true else { return }
        await save(.point(correction))
    }

    private enum Decision {
        case proposal(SampleCorrectionProposal)
        case point(FlightPointCorrection)
    }

    private func save(_ decision: Decision) async {
        pointConfirmation = nil
        saveState = .applying
        do {
            let result = switch decision {
                case let .proposal(proposal): try await report.services.corrections.apply(proposal)
                case let .point(correction): try await report.services.corrections.apply(correction)
            }
            // The coordinator's stale payload has neither dismissal filtering nor
            // journey membership. Only a new, accepted scene scan can authorize edits.
            receive(report.dataIssueScan)
            switch (decision, result) {
                case (.proposal, .applied): saveState = .applied
                case (.point, .applied): saveState = .refreshing(.pointApplied)
                case (_, .stale): saveState = .refreshing(.stale)
            }
            if report.selectedYear == initialDay.day.year {
                await report.rescanForIssues()
            }
            receive(report.dataIssueScan)
        } catch {
            Self.logger.correctionApplyFailed(
                issueID: .restricted(.identifier, reviewID),
                attachments: [.error(error, name: "sample-correction-error")],
            )
            // The scene can publish while the write is suspended, even if the
            // view missed that change. Keep the new evidence and the write error.
            receive(report.dataIssueScan)
            saveState = .failed(error.localizedDescription)
        }
    }

    private static func prepare(
        _ review: GPSCorrectionReview,
        journeys: [FlightJourney],
    ) -> FlightReviewPresentation {
        logger.measure(.prepareReview, budget: .milliseconds(100)) {
            FlightReviewPresentation(review: review, journeys: journeys)
        }
    }
}
