import Foundation
import RegionKit

/// Metadata from the live visit callback. History and the durable outbox keep their existing
/// observation format; neither can replay a visit as a new arrival.
public enum RegionVisitPhase: Sendable, Equatable {
    case ongoing(arrival: Date)
    case ended(departure: Date)
    case unknown
}

/// Enough information to check a correction or device cutoff without persisting coordinates.
struct RegionStopSupport: Codable, Hashable, Sendable {
    let id: UUID
    let time: Date
    let region: Region

    init(_ sample: LocationSample, in region: Region) {
        id = sample.id
        time = sample.timestamp
        self.region = region
    }
}

/// One bounded stationary candidate and one open system visit. Every ordinary intermediate
/// fix can break the candidate, even when it arrives too soon to count as an independent anchor.
struct RegionStopEvidence {
    enum Result {
        case inconclusive
        case needsVisitFix
        case stopped(Set<RegionStopSupport>)
    }

    private struct NamedFix {
        let region: Region
        let sample: LocationSample
    }

    private var anchors: [LocationSample] = []
    private var latestFix: NamedFix?
    private var ongoingVisit: NamedFix?
    private var lastVisitChange: Date?
    private var lastFixTime: Date?

    var support: Set<RegionStopSupport> {
        var support: Set<RegionStopSupport> = []
        if let latestFix {
            support.formUnion(anchors.map { RegionStopSupport($0, in: latestFix.region) })
            support.insert(RegionStopSupport(latestFix.sample, in: latestFix.region))
        }
        if let ongoingVisit {
            support.insert(RegionStopSupport(ongoingVisit.sample, in: ongoingVisit.region))
        }
        return support
    }

    mutating func discard(_ invalid: Set<RegionStopSupport>) {
        let ids = Set(invalid.map(\.id))
        if anchors.contains(where: { ids.contains($0.id) }) {
            anchors.removeAll()
        }
        if let latestFix, ids.contains(latestFix.sample.id) {
            self.latestFix = nil
            anchors.removeAll()
        }
        if let ongoingVisit, ids.contains(ongoingVisit.sample.id) {
            self.ongoingVisit = nil
        }
    }

    mutating func observe(
        _ sample: LocationSample,
        region: Region?,
        visit: RegionVisitPhase?,
        now: Date,
    ) -> Result {
        if sample.source == .gpsVisit {
            return observeVisit(sample, region: region, phase: visit, now: now)
        }
        guard lastFixTime.map({ sample.timestamp > $0 }) ?? true,
              latestFix?.sample.id != sample.id, !anchors.contains(where: { $0.id == sample.id })
        else { return .inconclusive }
        lastFixTime = sample.timestamp
        guard let region, Self.stationaryMotion(sample) else {
            anchors.removeAll()
            latestFix = nil
            ongoingVisit = nil
            return .inconclusive
        }

        let fix = NamedFix(region: region, sample: sample)
        if latestFix?.region != region {
            anchors.removeAll()
        }
        latestFix = fix
        if let ongoingVisit, sample.timestamp > ongoingVisit.sample.timestamp {
            self.ongoingVisit = nil
            if Self.confirms(ongoingVisit, fix: fix, now: now) {
                return .stopped([
                    RegionStopSupport(ongoingVisit.sample, in: region),
                    RegionStopSupport(sample, in: region),
                ])
            }
        }
        guard sample.horizontalAccuracy <= GPSCorrectionPolicy.maximumHorizontalAccuracyMeters
        else {
            anchors.removeAll()
            return .inconclusive
        }
        let earliest = sample.timestamp
            .addingTimeInterval(-GPSCorrectionPolicy.Ground.sparseMaximumWindow)
        anchors.removeAll { $0.timestamp < earliest }
        if anchors.contains(where: { !Self.overlaps(sample, $0) }) {
            anchors.removeAll()
        }
        if let previous = anchors.last, sample.timestamp.timeIntervalSince(previous.timestamp)
            < GPSCorrectionPolicy.Trajectory.minimumAnchorInterval
        {
            return .inconclusive
        }
        anchors.append(sample)
        guard Self.isFresh(sample, now: now),
              let supporting = FlightGroundInference.stationaryStopAnchors(anchors)
        else { return .inconclusive }
        anchors = [sample]
        return .stopped(Set(supporting.map { RegionStopSupport($0, in: region) }))
    }

    private mutating func observeVisit(
        _ sample: LocationSample,
        region: Region?,
        phase: RegionVisitPhase?,
        now: Date,
    ) -> Result {
        switch phase {
            case let .ended(departure):
                guard lastVisitChange.map({ departure >= $0 }) ?? true else { return .inconclusive }
                lastVisitChange = departure
                ongoingVisit = nil
                anchors.removeAll()
            case let .ongoing(arrival):
                guard arrival == sample.timestamp, arrival <= now,
                      lastVisitChange.map({ arrival > $0 }) ?? true
                else { return .inconclusive }
                lastVisitChange = arrival
                ongoingVisit = nil
                guard let region else { return .inconclusive }
                let visit = NamedFix(region: region, sample: sample)
                if let latestFix, latestFix.sample.timestamp >= arrival {
                    guard latestFix.region == region,
                          Self.withinVisitRadius(visit.sample, latestFix.sample)
                    else { return .inconclusive }
                    if Self.confirms(visit, fix: latestFix, now: now) {
                        return .stopped([
                            RegionStopSupport(sample, in: region),
                            RegionStopSupport(latestFix.sample, in: region),
                        ])
                    }
                } else if let lastFixTime, lastFixTime >= arrival {
                    // An uncertain or moving observation after this arrival already superseded it.
                    return .inconclusive
                }
                ongoingVisit = visit
                return .needsVisitFix
            case .unknown, nil:
                ongoingVisit = nil
                anchors.removeAll()
        }
        return .inconclusive
    }

    private static func confirms(_ visit: NamedFix, fix: NamedFix, now: Date) -> Bool {
        visit.region == fix.region && visit.sample.id != fix.sample.id
            && fix.sample.timestamp > visit.sample.timestamp
            && isFresh(fix.sample, now: now)
            && withinVisitRadius(visit.sample, fix.sample)
    }

    private static func withinVisitRadius(_ a: LocationSample, _ b: LocationSample) -> Bool {
        a.coordinate.distance(to: b.coordinate) + a.horizontalAccuracy + b.horizontalAccuracy
            <= GPSCorrectionPolicy.Trajectory.groundRadiusMeters
    }

    private static func overlaps(_ a: LocationSample, _ b: LocationSample) -> Bool {
        a.coordinate.distance(to: b.coordinate) <= a.horizontalAccuracy + b.horizontalAccuracy
    }

    private static func stationaryMotion(_ sample: LocationSample) -> Bool {
        guard let speed = sample.motion?.speed else { return true }
        return speed.metersPerSecond.isFinite && speed.accuracyMetersPerSecond.isFinite
            && speed.metersPerSecond >= 0 && speed.accuracyMetersPerSecond >= 0
            && speed.metersPerSecond <= speed.accuracyMetersPerSecond
            && (speed.metersPerSecond + speed.accuracyMetersPerSecond) * 3.6
            <= GPSCorrectionPolicy.Trajectory.maximumGroundSpeedKMH
    }

    private static func isFresh(_ sample: LocationSample, now: Date) -> Bool {
        abs(now.timeIntervalSince(sample.timestamp)) <= CurrentRegionResolver.maximumFixAge
    }
}
