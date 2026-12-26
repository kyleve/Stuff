import RegionKit
import WhereCore

/// The scene and standalone scanner publish through the same presentation seam.
@MainActor
protocol ResolutionSource {
    var resolutionState: ResolutionSourceState { get }
    func refreshResolution(year: Int, primaryRegions: [Region]) async
    func didDismissIssue(id: DataIssueID, year: Int)
}

extension ResolutionSource {
    func didDismissIssue(id _: DataIssueID, year _: Int) {}
}

extension DataIssueScanResult {
    /// A dismissal changes what can be offered on this day. It does not
    /// constitute a fresh reading or a reassessment of any recording.
    func dismissingIssue(id: DataIssueID) -> Self {
        guard issues.contains(where: { $0.id == id }) else { return self }
        return Self(
            revision: revision,
            issues: issues.filter { $0.id != id },
            reviews: reviews.compactMap { $0.id == id ? $0.dismissingProposal() : $0 },
            completedFlights: completedFlights,
            journeys: journeys,
            nextReassessmentAt: nextReassessmentAt,
        )
    }
}

enum ResolutionSourceState {
    case idle
    case loaded(year: Int, scan: DataIssueScanResult)
    case failed(year: Int, message: String, previous: DataIssueScanResult?)

    var year: Int? {
        switch self {
            case .idle: nil
            case let .loaded(year, _), let .failed(year, _, _): year
        }
    }

    var scan: DataIssueScanResult? {
        switch self {
            case .idle: nil
            case let .loaded(_, scan): scan
            case let .failed(_, _, previous): previous
        }
    }
}

extension YearReportModel: ResolutionSource {
    var resolutionState: ResolutionSourceState {
        if let dataIssueScanError {
            return .failed(year: selectedYear, message: dataIssueScanError, previous: dataIssueScan)
        }
        if let dataIssueScan {
            return .loaded(year: selectedYear, scan: dataIssueScan)
        }
        return .idle
    }

    func refreshResolution(year: Int, primaryRegions _: [Region]) async {
        if selectedYear == year, dataIssueScan == nil, dataIssueScanError == nil {
            await refreshDataIssueCount(force: false)
        }
    }

    func didDismissIssue(id: DataIssueID, year: Int) {
        acceptIssueDismissal(id: id, year: year)
    }
}
