import Foundation

/// Compares independent recordings from one scan without changing their evidence.
enum FlightJourneyReconciler {
    /// The intersection must cover at least half of each recording's supported travel.
    private static let minimumOverlapFraction = 0.5
    /// Look this far outside the earlier departure and later destination for nearby fixes.
    private static let endpointWindow: TimeInterval = 30 * 60
    /// Only compare fixes from different devices recorded within two minutes of each other.
    private static let maximumTimeDifference: TimeInterval = 2 * 60
    /// Both uncertainty circles must fit within this distance at each end of the route.
    private static let endpointDistanceMeters = 2000.0
    /// Convert km/h to m/s to bound the possible separation even at zero elapsed time.
    private static let maximumMetersPerSecond =
        GPSCorrectionPolicy.Trajectory.maximumPlausibleSpeedKMH / 3.6

    static func reconcile(
        flights: [FlightAssessment],
        samples: [LocationSample],
        now: Date,
    ) -> [FlightJourney] {
        var recordings = flights.map(Recording.init).sorted { $0.start < $1.start }
        var lastByDevice: [RecordingDeviceID: Int] = [:]
        for index in recordings.indices {
            guard let device = recordings[index].device else { continue }
            if let previous = lastByDevice.updateValue(index, forKey: device) {
                recordings[previous].nextStart = recordings[index].start
                recordings[index].previousEnd = recordings[previous].end
            }
        }
        guard lastByDevice.count > 1 else { return journeys(from: recordings) }

        // A reused departure identity is ambiguous even if its two flights are far apart.
        let byID = Dictionary(grouping: flights, by: \.id)
        let repeated = Set(byID.filter { $0.value.count > 1 }.keys)
        let evidence = Evidence(samples: samples, now: now)
        for left in recordings.indices {
            let first = recordings[left]
            guard let firstDevice = first.device,
                  !repeated.contains(first.flight.id) else { continue }
            for right in (left + 1) ..< recordings.endIndex {
                let second = recordings[right]
                guard second.start < first.end else { break }
                guard let secondDevice = second.device, secondDevice != firstDevice,
                      !repeated.contains(second.flight.id),
                      first.overlaps(second),
                      evidence.matches(first, second)
                else { continue }
                recordings[left].matches.insert(right)
                recordings[right].matches.insert(left)
            }
        }
        return journeys(from: recordings)
    }

    /// A chain of plausible pairs can bridge separate trips. Only a complete
    /// component qualifies. Same-device recordings never have an edge.
    private static func journeys(from recordings: [Recording]) -> [FlightJourney] {
        var visited: Set<Int> = []
        var result: [FlightJourney] = []
        for index in recordings.indices where visited.insert(index).inserted {
            var component = [index]
            var cursor = 0
            while cursor < component.count {
                for neighbor in recordings[component[cursor]].matches
                    where visited.insert(neighbor).inserted
                {
                    component.append(neighbor)
                }
                cursor += 1
            }
            let members = component.map { recordings[$0].flight }
            if component.allSatisfy({ recordings[$0].matches.count == members.count - 1 }) {
                result.append(FlightJourney(members: members))
            } else {
                result.append(contentsOf: members.map(FlightJourney.init))
            }
        }
        return result.sorted { $0.id < $1.id }
    }

    private struct Recording {
        let flight: FlightAssessment
        let device: RecordingDeviceID?
        let periods: [DateInterval]
        let duration: TimeInterval
        var previousEnd: Date?
        var nextStart: Date?
        var matches: Set<Int> = []

        init(_ flight: FlightAssessment) {
            self.flight = flight
            device = switch flight.id.recordingSource {
                case let .device(id): id
                case .legacy: nil
            }
            periods = flight.supportedPeriods
            duration = periods.reduce(0) { $0 + $1.duration }
        }

        /// FlightAssessment requires at least one supported interval.
        var start: Date {
            periods[0].start
        }

        var end: Date {
            periods[periods.count - 1].end
        }

        /// The periods are already disjoint on each track. Advancing the
        /// earlier end counts each common second once and skips all gaps.
        func overlaps(_ other: Self) -> Bool {
            var left = 0
            var right = 0
            var overlap: TimeInterval = 0
            while left < periods.count, right < other.periods.count {
                let a = periods[left]
                let b = other.periods[right]
                let start = max(a.start, b.start)
                let end = min(a.end, b.end)
                if start < end {
                    overlap += end.timeIntervalSince(start)
                }
                if a.end <= b.end {
                    left += 1
                }
                if b.end <= a.end {
                    right += 1
                }
            }
            return overlap > 0 && overlap >= max(duration, other.duration) * minimumOverlapFraction
        }
    }

    private struct Evidence {
        private var tracks: [RecordingDeviceID: [LocationSample]] = [:]
        private var conflicts: Set<LocationSample.ID> = []

        init(samples: [LocationSample], now: Date) {
            var seen: [LocationSample.ID: Int] = [:]
            for (index, sample) in samples.enumerated() {
                guard sample.timestamp <= now else { continue }
                // Even an unusable or manually asserted copy can make the identity
                // of a GPS fix ambiguous. Check that before selecting GPS evidence.
                if let previous = seen.updateValue(index, forKey: sample.id) {
                    guard sample != samples[previous] else { continue }
                    conflicts.insert(sample.id)
                }
                if sample.source.isGPS, FlightTrajectoryAnalyzer.isUsable(sample),
                   let device = sample.recordingDeviceID
                {
                    tracks[device, default: []].append(sample)
                }
            }
            for device in tracks.keys {
                tracks[device]?.sort { $0.timestamp < $1.timestamp }
            }
        }

        func matches(_ first: Recording, _ second: Recording) -> Bool {
            let start = min(first.start, second.start)
            let end = max(first.end, second.end)
            let left = observations(for: first, start: start, end: end)
            let right = observations(for: second, start: start, end: end)
            guard !left.isEmpty, !right.isEmpty,
                  !left.contains(where: { conflicts.contains($0.id) }),
                  !right.contains(where: { conflicts.contains($0.id) })
            else { return false }

            // Check the entire trip, including unsupported gaps. A contradictory
            // fix can veto even if it is too coarse to corroborate an endpoint.
            var origins: Set<LocationSample> = []
            var destinations: Set<LocationSample> = []
            let accuracyLimit = GPSCorrectionPolicy.maximumHorizontalAccuracyMeters
            var lower = right.startIndex
            for a in left {
                let earliest = a.timestamp.addingTimeInterval(-maximumTimeDifference)
                while lower < right.endIndex, right[lower].timestamp < earliest {
                    lower += 1
                }
                for b in right[lower...] {
                    let seconds = abs(a.timestamp.timeIntervalSince(b.timestamp))
                    guard seconds <= maximumTimeDifference else { break }
                    let distance = a.coordinate.distance(to: b.coordinate)
                    let uncertainty = a.horizontalAccuracy + b.horizontalAccuracy
                    guard distance - uncertainty <= maximumMetersPerSecond * seconds
                    else { return false }
                    guard a.horizontalAccuracy <= accuracyLimit,
                          b.horizontalAccuracy <= accuracyLimit,
                          distance + uncertainty <= endpointDistanceMeters
                    else { continue }
                    if a.timestamp <= start, b.timestamp <= start {
                        origins.insert(a)
                        origins.insert(b)
                    } else if a.timestamp >= end, b.timestamp >= end {
                        destinations.insert(a)
                        destinations.insert(b)
                    }
                }
            }
            guard !origins.isEmpty, !destinations.isEmpty else { return false }
            return origins.allSatisfy { origin in
                destinations.allSatisfy { destination in
                    let distance = origin.coordinate.distance(to: destination.coordinate)
                    let uncertainty = origin.horizontalAccuracy + destination.horizontalAccuracy
                    return distance - uncertainty > endpointDistanceMeters
                }
            }
        }

        /// An asymmetric recording may need observations outside its own flight.
        /// Stop before borrowing support from another trip on this device.
        private func observations(
            for recording: Recording,
            start: Date,
            end: Date,
        ) -> ArraySlice<LocationSample> {
            guard let device = recording.device, let track = tracks[device] else { return [] }
            let earliest = start.addingTimeInterval(-endpointWindow)
            let latest = end.addingTimeInterval(endpointWindow)
            let lower = track.flightPartitionIndex { sample in
                if let previous = recording.previousEnd,
                   sample.timestamp <= previous
                {
                    return false
                }
                return sample.timestamp >= earliest
            }
            let upper = track.flightPartitionIndex { sample in
                if let next = recording.nextStart, sample.timestamp >= next {
                    return true
                }
                return sample.timestamp > latest
            }
            guard lower < upper else { return [] }
            return track[lower ..< upper]
        }
    }
}
