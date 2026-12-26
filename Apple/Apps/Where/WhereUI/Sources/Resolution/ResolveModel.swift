import Foundation
import Observation
import PeriscopeCore
import RegionKit
import WhereCore

/// Mirrors the scene's coherent scan for correction navigation and dismiss actions.
/// Standalone consumers can load through the same Core scanner.
@MainActor
@Observable
public final class ResolveModel {
    struct FlightMonth: Identifiable {
        let id: CalendarDay
        let rows: [FlightRow]
    }

    enum FlightRow: Identifiable {
        case notice(GPSCorrectionReview)
        case issue(any DataIssue)

        var id: DataIssueID {
            switch self {
                case let .notice(review): review.id
                case let .issue(issue): issue.id
            }
        }

        var day: CalendarDay {
            switch self {
                case let .notice(review): review.day.day
                case let .issue(issue): issue.sortKey
            }
        }
    }

    private var state: ResolutionSourceState
    private var dismissedIssueIDs: Set<DataIssueID> = []
    private var loadRequestID = UUID()

    private var scan: DataIssueScanResult? {
        applyingDismissals(to: state.scan)
    }

    /// A new scan may have arrived between activating a link and mounting
    /// the destination, before the list's refresh task has accepted it.
    var latestScan: DataIssueScanResult? {
        let latest = source.resolutionState
        guard latest.year == state.year else { return nil }
        return applyingDismissals(to: latest.scan)
    }

    private func applyingDismissals(to scan: DataIssueScanResult?) -> DataIssueScanResult? {
        guard scan?.revision == state.scan?.revision else { return scan }
        return dismissedIssueIDs.reduce(scan) { $0?.dismissingIssue(id: $1) }
    }

    public var dataIssues: [any DataIssue] {
        scan?.issues ?? []
    }

    public var reviews: [GPSCorrectionReview] {
        scan?.reviews ?? []
    }

    public var loadError: String? {
        switch state {
            case .idle, .loaded: nil
            case let .failed(_, message, _): message
        }
    }

    public var hasLoaded: Bool {
        state.year != nil
    }

    func hasLoaded(year: Int) -> Bool {
        state.year == year
    }

    private let services: WhereServices
    private let source: any ResolutionSource
    private static let logger = WhereLog.session(ResolveModelLog.self)

    public convenience init(services: WhereServices, preferences: WherePreferences) {
        self.init(
            services: services,
            source: ScannerResolutionSource(scanner: services.resolution, preferences: preferences),
        )
    }

    init(services: WhereServices, source: any ResolutionSource) {
        self.services = services
        self.source = source
        state = source.resolutionState
    }

    public func load(year: Int, primaryRegions: [Region]) async {
        guard !Task.isCancelled else { return }
        let requestID = UUID()
        loadRequestID = requestID
        if state.year != year {
            state = .idle
            dismissedIssueIDs.removeAll()
        }
        await source.refreshResolution(year: year, primaryRegions: primaryRegions)
        guard requestID == loadRequestID, !Task.isCancelled else { return }
        let next = source.resolutionState
        guard next.year == nil || next.year == year else { return }
        // A failed rescan may return the same revision, before the scanner
        // has observed a committed dismissal. Keep that suggestion hidden.
        if state.scan?.revision != next.scan?.revision {
            dismissedIssueIDs.removeAll()
        }
        state = next
    }

    /// Core looks up every recording by both its assessment ID and departure
    /// time. A pending member can belong to an already confirmed journey.
    func journeys(for review: GPSCorrectionReview) -> [FlightJourney] {
        guard let scan = state.scan, state.year == review.day.day.year else { return [] }
        return review.orderedJourneys(scan.journeys(for: review))
    }

    var flightMonths: [FlightMonth] {
        // Actionable reviews already have issue rows, including their dismiss action.
        let notices = reviews.filter { $0.proposal == nil }.map(FlightRow.notice)
        let issues = dataIssues.filter { $0.category == .flightDay }.map(FlightRow.issue)
        let months = Dictionary(grouping: notices + issues) { row in
            CalendarDay(year: row.day.year, month: row.day.month, day: 1)
        }
        return months.map { day, rows in
            FlightMonth(id: day, rows: rows.sorted { $0.day > $1.day })
        }.sorted { $0.id > $1.id }
    }

    func review(for issue: any DataIssue) -> GPSCorrectionReview? {
        reviews.first { $0.id == issue.id }
    }

    public func dismiss(_ issue: any DataIssue) async {
        guard issue.isDismissible, let year = state.year else { return }
        do {
            try await services.journal.dismissIssue(id: issue.id)
            guard state.year == year else { return }
            dismissedIssueIDs.insert(issue.id)
            source.didDismissIssue(id: issue.id, year: year)
        } catch {
            Self.logger.dismissFailed(
                issueID: .restricted(.identifier, issue.id.storeURL.absoluteString),
                error: .restricted(.errorDetails, error),
            )
        }
    }
}

extension GPSCorrectionReview {
    /// The same journey leads the day's summary and its detail, including
    /// when a dismissal changes which journey needs the traveler's attention.
    func orderedJourneys(_ journeys: [FlightJourney]) -> [FlightJourney] {
        let ordered = journeys.sorted { $0.id < $1.id }
        guard let primary = primaryJourney(in: ordered) else { return ordered }
        return [primary] + ordered.filter { $0.id != primary.id }
    }
}
