import Foundation

/// A journey describes what the recordings jointly support in one scan. It
/// never replaces the per-device assessments used to authorize corrections.
public struct FlightJourney: Identifiable, Hashable, Sendable {
    /// Conflicting rows can reuse a departure UUID at different times. Preserve
    /// both occurrences without changing the identity of any stored observation.
    public struct MemberID: Hashable, Comparable, Sendable {
        private let assessment: FlightAssessment.ID
        private let departure: Date

        public init(_ flight: FlightAssessment) {
            assessment = flight.id
            departure = flight.startedAt
        }

        public static func < (lhs: Self, rhs: Self) -> Bool {
            if lhs.departure != rhs.departure {
                return lhs.departure < rhs.departure
            }
            if lhs.assessment.departureSampleID != rhs.assessment.departureSampleID {
                return lhs.assessment.departureSampleID.uuidString < rhs.assessment
                    .departureSampleID.uuidString
            }
            switch (lhs.assessment.recordingSource, rhs.assessment.recordingSource) {
                case (.legacy, .legacy): return false
                case (.legacy, .device): return true
                case (.device, .legacy): return false
                case let (.device(a), .device(b)): return a.rawValue.uuidString < b.rawValue
                .uuidString
            }
        }
    }

    public struct ID: Hashable, Comparable, Sendable {
        fileprivate let recordings: [MemberID]

        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.recordings.lexicographicallyPrecedes(rhs.recordings)
        }
    }

    public let id: ID
    public let members: [FlightAssessment]
    public let representative: FlightAssessment
    public let completedPeriods: [DateInterval]
    public let noticeDate: Date

    public var progress: FlightAssessment.Progress {
        representative.progress
    }

    public var isPending: Bool {
        representative.isPending
    }

    public init(_ flight: FlightAssessment) {
        self.init(members: [flight])
    }

    public init(members: [FlightAssessment]) {
        let ordered = members.sorted { MemberID($0) < MemberID($1) }
        guard let first = ordered.first else {
            preconditionFailure("A journey needs at least one recording")
        }
        self.members = ordered
        id = ID(recordings: ordered.map(MemberID.init))

        // The order also breaks ties when two devices confirm simultaneously.
        let completed = ordered.filter { !$0.isPending }
        completedPeriods = FlightAssessment
            .supportedPeriods(for: completed.flatMap(\.supportedIntervals))
        if let latest = completed.max(by: { left, right in
            guard let a = left.progress.arrival,
                  let b = right.progress.arrival else { return false }
            return a.confirmedAt < b.confirmedAt
        }), let arrival = latest.progress.arrival {
            representative = latest
            noticeDate = arrival.confirmedAt
        } else {
            let last = ordered.max { $0.lastSupportedTravelAt < $1.lastSupportedTravelAt } ?? first
            representative = ordered.first { flight in
                switch flight.progress {
                    case .flightLikely: true
                    case .awaitingArrival, .completed: false
                }
            } ?? last
            noticeDate = last.lastSupportedTravelAt
        }
    }

    public func completedDays(in calendar: Calendar) -> Set<CalendarDay> {
        members.reduce(into: Set<CalendarDay>()) { days, flight in
            days.formUnion(flight.completedDays(in: calendar))
        }
    }
}
