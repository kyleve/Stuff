import Foundation
import RegionKit
import WhereCore

/// An invented equatorial route, not exported personal location history. Its
/// structure exercises short callbacks, a recording gap, a turning approach,
/// and delayed arrival confirmation without retaining a real itinerary.
enum FlightTrajectoryFixtures {
    static let start = Date(timeIntervalSince1970: 1_767_225_600)
    static let device = RecordingDeviceID(rawValue: sampleID(9000))

    struct Trace {
        let samples: [LocationSample]
        let departureNoiseID: UUID
        let shortIntervalID: UUID
        let lastCruiseAt: Date
        let firstGroundAt: Date
        let readyAt: Date
    }

    struct SparseLayoverTrace {
        let samples: [LocationSample]
        let layoverSampleIDs: Set<UUID>
        let airborneSampleIDs: Set<UUID>
        let firstGroundAt: Date
        let readyAt: Date
    }

    static func sampleID(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
    }

    static func date(minutes: Double) -> Date {
        start.addingTimeInterval(minutes * 60)
    }

    static func sample(
        _ number: Int,
        minutes: Double,
        east: Double,
        north: Double = 0,
        accuracy: Double = 5,
        deviceID: RecordingDeviceID? = device,
        source: SampleSource = .gpsSignificantChange,
        motion: LocationMotion? = nil,
    ) -> LocationSample {
        LocationSample(
            id: sampleID(number),
            timestamp: date(minutes: minutes),
            coordinate: Coordinate(latitude: north / 111.195, longitude: east / 111.195),
            horizontalAccuracy: accuracy,
            source: source,
            recordingDeviceID: deviceID,
            assertedByDeviceID: source.isGPS ? nil : device,
            motion: motion,
        )
    }

    /// Two phones observe the same 600 km cruise. Only the second sees ground dwell.
    struct PairedFlight {
        let secondDevice = RecordingDeviceID(rawValue: sampleID(9001))
        let now = date(minutes: 50)
        let pending = [
            sample(1, minutes: 0, east: 0),
            sample(2, minutes: 20, east: 300),
            sample(3, minutes: 40, east: 600),
        ]
        var confirmed: [LocationSample] {
            [
                sample(101, minutes: 0, east: 0, deviceID: secondDevice),
                sample(102, minutes: 20, east: 300, deviceID: secondDevice),
                sample(103, minutes: 40, east: 600, deviceID: secondDevice),
                sample(104, minutes: 45, east: 600, deviceID: secondDevice),
                sample(105, minutes: 50, east: 600, deviceID: secondDevice),
            ]
        }

        /// Both detours fit the individual tracks, but the phones are 200 km apart.
        var conflictingFixes: [LocationSample] {
            [
                sample(4, minutes: 10, east: 150, north: 100),
                sample(106, minutes: 10, east: 150, north: -100, deviceID: secondDevice),
            ]
        }
    }

    static func turningFlight() -> Trace {
        Trace(
            samples: [
                sample(1, minutes: 0, east: 0),
                sample(2, minutes: 5, east: 0),
                sample(3, minutes: 10, east: 0),
                sample(4, minutes: 11, east: 1),
                sample(5, minutes: 15, east: 5),
                sample(6, minutes: 20, east: 45),
                sample(7, minutes: 25, east: 120),
                sample(8, minutes: 25 + 5.0 / 60, east: 121.25),
                sample(9, minutes: 30, east: 195),
                sample(10, minutes: 105, east: 1320),
                sample(11, minutes: 110, east: 1395),
                sample(12, minutes: 115, east: 1470),
                // A turn away from the eventual arrival, then back toward it.
                sample(13, minutes: 120, east: 1490, north: -5),
                sample(14, minutes: 125, east: 1462, north: -8),
                sample(15, minutes: 130, east: 1444, north: 8),
                sample(16, minutes: 135, east: 1445, north: 8),
                sample(17, minutes: 140, east: 1445, north: 8),
                sample(18, minutes: 145, east: 1445, north: 8),
            ],
            departureNoiseID: sampleID(4),
            shortIntervalID: sampleID(8),
            lastCruiseAt: date(minutes: 115),
            firstGroundAt: date(minutes: 130),
            readyAt: date(minutes: 140),
        )
    }

    /// Recording resumes during cruise after a long gap from a ground observation.
    static func resumedFlight() -> [LocationSample] {
        [
            sample(1, minutes: 0, east: 0),
            sample(2, minutes: 5, east: 0),
            sample(3, minutes: 10, east: 0),
            sample(4, minutes: 270, east: 3200),
            sample(5, minutes: 275, east: 3260),
            sample(6, minutes: 280, east: 3320),
            sample(7, minutes: 285, east: 3380),
            sample(8, minutes: 290, east: 3380),
            sample(9, minutes: 295, east: 3380),
        ]
    }

    /// Two corroborated locations separated by a flight-speed recording gap.
    /// No motion sensor values or invented intermediate fixes establish this trip.
    static func sparseFlight() -> [LocationSample] {
        [
            sample(1, minutes: 0, east: 0),
            sample(2, minutes: 5, east: 0),
            sample(3, minutes: 275, east: 4000),
            sample(4, minutes: 280, east: 4000),
            sample(5, minutes: 285, east: 4000),
        ]
    }

    /// A 200 km flight whose only observations are stationary at either end.
    static func shortSparseFlight() -> [LocationSample] {
        [
            sample(1, minutes: 0, east: 0),
            sample(2, minutes: 5, east: 0),
            sample(3, minutes: 25, east: 200),
            sample(4, minutes: 30, east: 200),
            sample(5, minutes: 35, east: 200),
        ]
    }

    /// A ten-hour flight with dense callbacks and observed arrival dwell.
    static func denseFlight(cruiseSampleCount: Int) -> [LocationSample] {
        (0 ..< cruiseSampleCount).map { index in
            sample(
                10000 + index,
                minutes: 20 + Double(index) * 600 / Double(cruiseSampleCount),
                east: 100 + Double(index) * 7500 / Double(cruiseSampleCount),
            )
        } + [
            sample(10000 + cruiseSampleCount, minutes: 625, east: 7600),
            sample(10001 + cruiseSampleCount, minutes: 630, east: 7600),
            sample(10002 + cruiseSampleCount, minutes: 635, east: 7600),
        ]
    }

    /// Two stationary observations cannot confirm a dwell, but they must keep
    /// their presence when the surrounding cruise segments are corrected.
    static func sparseLayover() -> SparseLayoverTrace {
        SparseLayoverTrace(
            samples: [
                sample(1, minutes: 0, east: 0),
                sample(2, minutes: 5, east: 75),
                sample(3, minutes: 10, east: 150),
                sample(4, minutes: 30, east: 150),
                sample(5, minutes: 35, east: 225),
                sample(6, minutes: 40, east: 300),
                sample(7, minutes: 45, east: 300),
                sample(8, minutes: 50, east: 300),
            ],
            layoverSampleIDs: [sampleID(3), sampleID(4)],
            airborneSampleIDs: [sampleID(2), sampleID(5)],
            firstGroundAt: date(minutes: 40),
            readyAt: date(minutes: 50),
        )
    }

    struct SeparatedFlightsTrace {
        let samples: [LocationSample]
        let earlierLastObservationAt: Date
        let laterStartedAt: Date
        let laterFirstGroundAt: Date
        let readyAt: Date
    }

    struct MixedFlightsTrace {
        let samples: [LocationSample]
        let pendingSampleIDs: Set<UUID>
        let completedAirborneSampleIDs: Set<UUID>
        let readyAt: Date
    }

    /// Both trips fall on one day. A gap separates their cruise evidence, and
    /// only one trip has observed arrival, in either chronological order.
    static func mixedFlights(pendingFirst: Bool, separateDevices: Bool) -> MixedFlightsTrace {
        var earlier = [
            sample(1, minutes: 0, east: 0),
            sample(2, minutes: 5, east: 75),
            sample(3, minutes: 10, east: 150),
        ]
        let laterDevice = separateDevices ? RecordingDeviceID(rawValue: sampleID(9001)) : device
        var later = [
            sample(101, minutes: 240, east: 150, deviceID: laterDevice),
            sample(102, minutes: 245, east: 225, deviceID: laterDevice),
            sample(103, minutes: 250, east: 300, deviceID: laterDevice),
        ]
        if pendingFirst {
            later += [
                sample(104, minutes: 255, east: 300, deviceID: laterDevice),
                sample(105, minutes: 260, east: 300, deviceID: laterDevice),
            ]
        } else {
            earlier += [
                sample(4, minutes: 15, east: 150),
                sample(5, minutes: 20, east: 150),
            ]
        }
        return MixedFlightsTrace(
            samples: earlier + later,
            pendingSampleIDs: Set((pendingFirst ? earlier : later).map(\.id)),
            completedAirborneSampleIDs: [sampleID(pendingFirst ? 102 : 2)],
            readyAt: date(minutes: 270),
        )
    }

    /// Recording stops during one flight and resumes on a separate trip three days later.
    static func separatedFlights(laterStartsWithTransition: Bool) -> SeparatedFlightsTrace {
        let earlier = turningFlight()
        let laterStart = 3.0 * 24 * 60
        var later = [
            sample(101, minutes: laterStart, east: 0),
            sample(102, minutes: laterStart + 5, east: 20),
            sample(103, minutes: laterStart + 10, east: 95),
            sample(104, minutes: laterStart + 15, east: 170),
            sample(105, minutes: laterStart + 20, east: 170),
            sample(106, minutes: laterStart + 25, east: 170),
        ]
        if !laterStartsWithTransition {
            later.removeFirst()
        }
        return SeparatedFlightsTrace(
            samples: earlier.samples.filter { $0.timestamp <= earlier.lastCruiseAt } + later,
            earlierLastObservationAt: earlier.lastCruiseAt,
            laterStartedAt: date(minutes: laterStart + (laterStartsWithTransition ? 0 : 5)),
            laterFirstGroundAt: date(minutes: laterStart + 15),
            readyAt: date(minutes: laterStart + 25),
        )
    }

    static func replacing(
        _ sample: LocationSample,
        timestamp: Date? = nil,
        motion: LocationMotion? = nil,
    ) -> LocationSample {
        LocationSample(
            id: sample.id,
            timestamp: timestamp ?? sample.timestamp,
            coordinate: sample.coordinate,
            horizontalAccuracy: sample.horizontalAccuracy,
            source: sample.source,
            recordingDeviceID: sample.recordingDeviceID,
            assertedByDeviceID: sample.assertedByDeviceID,
            motion: motion,
        )
    }
}
