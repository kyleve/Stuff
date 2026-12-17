import Foundation
import RegionKit

/// A derived review can explain an ongoing flight before any correction exists.
/// Only a ready state carries an applyable, evidence-bound proposal. A day's
/// ready edits can coexist with unfinished flights in its retained evidence.
public struct GPSCorrectionReview: Identifiable, Hashable, Sendable {
    public enum State: Hashable, Sendable {
        case pending(FlightAssessment)
        case ready(SampleCorrectionProposal, flight: FlightAssessment?)
        case completed(FlightAssessment)
    }

    public let id: DataIssueID
    public let day: DayPresence
    public let points: [SampleCorrectionPoint]
    public let state: State
    public let flights: [FlightAssessment]
    public let pointCorrections: [FlightPointCorrection]
    private let regionsByFlight: [FlightAssessment.ID: [Region]]

    public init(
        id: DataIssueID,
        day: DayPresence,
        points: [SampleCorrectionPoint],
        state: State,
        flights: [FlightAssessment] = [],
        pointCorrections: [FlightPointCorrection] = [],
    ) {
        var assessedFlights = flights
        if assessedFlights.isEmpty {
            switch state {
                case let .pending(flight), let .completed(flight): assessedFlights = [flight]
                case let .ready(_, flight): assessedFlights = flight.map { [$0] } ?? []
            }
        }
        let samples = points
            .map { AttributedLocationSample(sample: $0.sample, regions: $0.regions) }
        self.init(
            id: id,
            day: day,
            points: points,
            state: state,
            flights: assessedFlights,
            pointCorrections: pointCorrections,
            regionsByFlight: Self.endpointRegions(
                for: assessedFlights,
                samplesByID: Dictionary(grouping: samples, by: \.sample.id),
            ),
        )
    }

    init(
        id: DataIssueID,
        day: DayPresence,
        points: [SampleCorrectionPoint],
        state: State,
        flights: [FlightAssessment],
        pointCorrections: [FlightPointCorrection],
        regionsByFlight: [FlightAssessment.ID: [Region]],
    ) {
        self.id = id
        self.day = day
        self.points = points
        self.state = state
        self.flights = flights
        self.pointCorrections = pointCorrections
        self.regionsByFlight = flights.reduce(into: [:]) { result, flight in
            result[flight.id] = regionsByFlight[flight.id]
        }
    }

    /// Distinct known regions in departure, arrival order, even across local midnight.
    public func flightRegions(for flight: FlightAssessment) -> [Region] {
        regionsByFlight[flight.id] ?? []
    }

    public var flight: FlightAssessment? {
        switch state {
            case let .pending(flight), let .completed(flight): flight
            case let .ready(_, flight): flight
        }
    }

    public var proposal: SampleCorrectionProposal? {
        switch state {
            case let .ready(proposal, _): proposal
            case .pending, .completed: nil
        }
    }

    public var isPending: Bool {
        if case .pending = state {
            return true
        }
        return false
    }

    /// Dismiss only the actionable suggestion. Unfinished flights on the same
    /// day remain available as information, without a proposal or issue badge.
    public func dismissingProposal() -> Self? {
        guard proposal != nil else { return self }
        guard let pending = flights.last(where: \.isPending) else { return nil }
        return Self(
            id: id,
            day: day,
            points: points,
            state: .pending(pending),
            flights: flights,
            pointCorrections: pointCorrections,
            regionsByFlight: regionsByFlight,
        )
    }
}

extension GPSCorrectionReview {
    static func endpointRegions(
        for flights: [FlightAssessment],
        samplesByID: [LocationSample.ID: [AttributedLocationSample]],
    ) -> [FlightAssessment.ID: [Region]] {
        flights.reduce(into: [:]) { result, flight in
            func observation(_ id: LocationSample.ID) -> AttributedLocationSample? {
                guard !flight.airborneSampleIDs.contains(id),
                      let rows = samplesByID[id], let entry = rows.first,
                      rows.allSatisfy({ $0 == entry }),
                      entry.sample.source.isGPS else { return nil }
                let source = entry.sample.recordingDeviceID
                    .map(FlightAssessment.RecordingSource.device) ?? .legacy
                return source == flight.id.recordingSource ? entry : nil
            }

            // The analyzer can retain a previous stop hours before takeoff. Prefer
            // the starting fix and only fall back to ground near the takeoff leg.
            let start = observation(flight.id.departureSampleID)?.regions ?? []
            let takeoffWindow = GPSCorrectionPolicy.Trajectory.maximumTransitionDuration
            let end = flight.lastSupportedTravelAt
            var nearbyGround: Set<Region> = []
            var arrival: Set<Region> = []
            for id in flight.groundSampleIDs {
                guard let entry = observation(id) else { continue }
                if entry.sample.timestamp < end {
                    if abs(entry.sample.timestamp.timeIntervalSince(flight.startedAt)) <=
                        takeoffWindow
                    {
                        nearbyGround.formUnion(entry.regions)
                    }
                } else if !flight.isPending {
                    arrival.formUnion(entry.regions)
                }
            }
            let departure = start.isEmpty || start == [.other] ? nearbyGround : start
            let endpoints = departure == arrival ? [departure] : [departure, arrival]
            result[flight.id] = endpoints.compactMap { regions in
                guard regions.count == 1, let region = regions.first, region != .other else {
                    return nil
                }
                return region
            }
        }
    }
}
