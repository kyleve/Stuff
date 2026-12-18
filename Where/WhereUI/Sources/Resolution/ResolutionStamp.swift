import Observation
import SwiftUI
import WhereCore

extension EnvironmentValues {
    /// Only Resolve's pushed editors receive a target. The same forms can also
    /// open directly from Locations or Settings.
    @Entry var resolutionAction: ResolutionAction?
}

@MainActor
final class ResolutionAction {
    let target: DataIssueID
    private let stamp: ResolutionStamp

    init(target: DataIssueID, stamp: ResolutionStamp) {
        self.target = target
        self.stamp = stamp
    }

    func submit(backfill: ClosedRange<CalendarDay>? = nil) -> ResolutionStamp.Submission? {
        stamp.submit(target: target, backfill: backfill)
    }
}

/// One sheet opening. A committed correction and a fresh empty scan can arrive
/// in either order. Only the mounted empty branch can consume that pair.
@MainActor
@Observable
final class ResolutionStamp {
    struct ID: Hashable {
        private let value = UUID()
    }

    @MainActor
    final class Submission {
        let id = ID()
        let target: DataIssueID
        fileprivate let year: Int
        fileprivate let baseline: UUID
        fileprivate let validity: YearReportModel.ResolutionValidity
        private weak var opening: ResolutionStamp?

        fileprivate init(opening: ResolutionStamp, target: DataIssueID, baseline: UUID) {
            self.opening = opening
            self.target = target
            self.baseline = baseline
            year = opening.report.selectedYear
            validity = opening.report.resolutionValidity
        }

        func finish(success: Bool) {
            opening?.finish(self, success: success && !Task.isCancelled)
        }
    }

    private enum State {
        case idle
        case writing(Submission)
        case saved(Submission)
        case closed
    }

    private let report: YearReportModel
    private var state = State.idle
    private(set) var lastPress: ID?

    init(report: YearReportModel) {
        self.report = report
    }

    func action(for target: DataIssueID) -> ResolutionAction {
        ResolutionAction(target: target, stamp: self)
    }

    fileprivate func submit(
        target: DataIssueID,
        backfill: ClosedRange<CalendarDay>?,
    ) -> Submission? {
        if case .closed = state {
            return nil
        }
        // Even a rejected submission supersedes the previous one.
        state = .idle
        guard report.loadState == .loaded, case let .loaded(scan) = report.resolutionState,
              scan.contains(target, backfill: backfill)
        else { return nil }
        let submission = Submission(opening: self, target: target, baseline: scan.revision)
        state = .writing(submission)
        return submission
    }

    private func finish(_ submission: Submission, success: Bool) {
        guard case let .writing(current) = state, current === submission else { return }
        state = success && isCurrent(submission) ? .saved(submission) : .idle
    }

    private func isCurrent(_ submission: Submission) -> Bool {
        submission.year == report.selectedYear && submission.validity == report.resolutionValidity
    }

    func discardInvalidSubmission() {
        switch state {
            case let .writing(submission), let .saved(submission):
                if !isCurrent(submission) {
                    state = .idle
                }
            case .idle, .closed:
                break
        }
    }

    var validity: YearReportModel.ResolutionValidity {
        report.resolutionValidity
    }

    var ready: ID? {
        guard case let .saved(submission) = state, isCurrent(submission),
              report.loadState == .loaded, case let .loaded(scan) = report.resolutionState,
              scan.revision != submission.baseline, scan.issues.isEmpty, scan.reviews.isEmpty
        else { return nil }
        return submission.id
    }

    func consume(_ id: ID) {
        guard ready == id else { return }
        state = .idle
        lastPress = id
    }

    func close() {
        state = .closed
    }
}

extension DataIssueScanResult {
    fileprivate func contains(_ target: DataIssueID, backfill: ClosedRange<CalendarDay>?) -> Bool {
        let issue = issues.first { $0.id == target }
        guard let backfill else {
            return issue != nil || reviews.contains { $0.id == target }
        }
        guard case let .backfill(range) = issue?.resolution else { return false }
        return backfill.overlaps(range.start ... range.end)
    }
}
