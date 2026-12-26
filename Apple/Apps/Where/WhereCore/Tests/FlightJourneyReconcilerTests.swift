import Foundation
import Testing
@testable import WhereCore

struct FlightJourneyReconcilerTests {
    private let route = FlightTrajectoryFixtures.self
    private let pair = FlightTrajectoryFixtures.PairedFlight()

    @Test(arguments: [720.0, 1300.0])
    func observationsOutsideTheShorterFlightCorroborateBothEnds(start: Double) throws {
        // The second recorder misses the first two hours and ends ten minutes early.
        // Only the fixes outside that interval can place it with the first phone.
        let second = pair.secondDevice
        let samples = [
            route.sample(1, minutes: start - 4, east: 0),
            route.sample(2, minutes: start, east: 0),
            route.sample(3, minutes: start + 120, east: 1800),
            route.sample(4, minutes: start + 240, east: 3600),
            route.sample(5, minutes: start + 360, east: 5400),
            route.sample(6, minutes: start + 364, east: 5400),
            route.sample(101, minutes: start - 3, east: 0, deviceID: second),
            route.sample(102, minutes: start + 120, east: 1800, deviceID: second),
            route.sample(103, minutes: start + 240, east: 3600, deviceID: second),
            route.sample(104, minutes: start + 350, east: 5400, deviceID: second),
            route.sample(105, minutes: start + 365, east: 5400, deviceID: second),
            route.sample(106, minutes: start + 370, east: 5400, deviceID: second),
        ]
        let now = route.date(minutes: start + 370)
        let flights = FlightTrajectoryAnalyzer().analyze(samples: samples, now: now)
        try #require(flights.count == 2)
        #expect(flights[0].progress == .awaitingArrival)
        #expect(flights[0].supportedPeriods == [period(start ... start + 360)])
        let journeys = FlightJourneyReconciler.reconcile(
            flights: flights,
            samples: samples,
            now: now,
        )
        try #require(journeys.count == 1)
        let journey = journeys[0]
        #expect(Set(journey.members) == Set(flights))
        #expect(journey.representative == flights[1])
        #expect(journey.progress.arrival?.confirmedAt == now)
        #expect(journey.completedPeriods == [period(start + 120 ... start + 350)])
        let days = journey.completedDays(in: SampleCorrectionTestSupport.calendar)
        #expect(days.count == (start == 720 ? 1 : 2))
        #expect(FlightJourneyReconciler.reconcile(
            flights: flights.reversed(),
            samples: (samples + samples).reversed(),
            now: now,
        ) == journeys)
    }

    @Test func pendingJourneyPrefersCruiseWithoutExtendingItsNoticeThroughAWait() throws {
        let samples = pair.pending + pair.confirmed.dropLast()
        let journeys = infer(samples, now: pair.now)
        try #require(journeys.count == 1)
        let journey = journeys[0]
        #expect(Set(journey.members.map(\.progress)) == [.awaitingArrival, .flightLikely])
        #expect(journey.progress == .flightLikely)
        #expect(journey.noticeDate == route.date(minutes: 40))
        #expect(journey.completedPeriods.isEmpty)
    }

    @Test func latestConfirmationKeepsItsSourceAndUncertainTiming() throws {
        let samples = pair.pending + pair.confirmed + [
            route.sample(4, minutes: 80, east: 600),
            route.sample(5, minutes: 85, east: 600),
            route.sample(6, minutes: 90, east: 600),
        ]
        let now = route.date(minutes: 90)
        let journeys = infer(samples, now: now)
        try #require(journeys.count == 1)
        let journey = journeys[0]
        #expect(journey.members.compactMap(\.progress.arrival).count == 2)
        #expect(journey.representative.id.recordingSource == .device(route.device))
        #expect(journey.progress.arrival?.isTimingUncertain == true)
        #expect(journey.noticeDate == now)
        #expect(journey.completedPeriods == [period(0 ... 40)])
    }

    @Test func overlapUsesTheUnionOfSupportedIntervalsOnBothRecorders() {
        let first = flight(route.device, [0 ... 10, 0 ... 10, 30 ... 40])
        let samples = pair.pending + pair.confirmed
        // Exactly ten of twenty minutes overlap. Counting the repeated interval
        // twice would reject it. Counting silence would accept the middle case.
        let half = flight(pair.secondDevice, [20 ... 40])
        #expect(match([first, half], samples).count == 1)
        #expect(match([first, flight(pair.secondDevice, [10 ... 30])], samples).count == 2)
        #expect(match([first, flight(pair.secondDevice, [19.9 ... 40])], samples).count == 2)
        #expect(match([first, flight(pair.secondDevice, [20 ... 39.9])], samples).count == 2)
        let completed = FlightJourney(members: [first, half])
        #expect(completed.completedPeriods == [period(0 ... 10), period(20 ... 40)])
    }

    @Test func bothWindowsIncludeTheirBoundariesAndExcludeOtherLegs() {
        let first = flight(route.device, [0 ... 40])
        let second = flight(pair.secondDevice, [0 ... 40])
        let samples = [
            route.sample(1, minutes: -30, east: 0),
            route.sample(2, minutes: 70, east: 600),
            route.sample(3, minutes: -30, east: 0, deviceID: pair.secondDevice),
            route.sample(4, minutes: 70, east: 600, deviceID: pair.secondDevice),
        ]
        #expect(match([first, second], samples).count == 1)
        for index in [0, 1] {
            var outside = samples
            let time = samples[index].timestamp.addingTimeInterval(index == 0 ? -1 : 1)
            outside[index] = route.replacing(samples[index], timestamp: time)
            #expect(match([first, second], outside).count == 2)
        }
        let prior = flight(route.device, [-45 ... -15], departure: 12)
        let next = flight(route.device, [55 ... 85], departure: 13)
        #expect(match([first, second, prior], samples).count == 3)
        #expect(match([first, second, next], samples).count == 3)
    }

    @Test func endpointAgreementIncludesUncertaintyAndRequiresIndependentGPS() {
        let flights = [flight(route.device, [0 ... 40]), flight(pair.secondDevice, [0 ... 40])]
        let base = pair.pending + [route.sample(
            101,
            minutes: 40,
            east: 600,
            deviceID: pair.secondDevice,
        )]
        func origin(_ minutes: Double, east: Double, accuracy: Double = 250) -> LocationSample {
            route.sample(
                102,
                minutes: minutes,
                east: east,
                accuracy: accuracy,
                deviceID: pair.secondDevice,
            )
        }
        let valid = origin(-2, east: 1.74)
        #expect(match(flights, base + [valid]).count == 1)
        #expect(match(flights, base + [origin(-2, east: 1.75)]).count == 2)
        #expect(match(flights, base + [origin(-2.01, east: 0)]).count == 2)
        #expect(match(flights, base + [origin(-2, east: 0, accuracy: 251)]).count == 2)
        #expect(match(flights, base + [valid, origin(-2, east: 0)]).count == 2)
        #expect(match(flights, base).count == 2)
        let manual = route.sample(
            103,
            minutes: 0,
            east: 0,
            deviceID: pair.secondDevice,
            source: .manual,
        )
        #expect(match(flights, base + [manual]).count == 2)
    }

    @Test func distinctAreasAndDirectionAreRequired() {
        let flights = [flight(route.device, [0 ... 40]), flight(pair.secondDevice, [0 ... 40])]
        func journeys(destination: Double, reverse: Bool) -> [FlightJourney] {
            match(flights, [
                route.sample(1, minutes: 0, east: 0),
                route.sample(2, minutes: 40, east: destination),
                route.sample(
                    3,
                    minutes: -1,
                    east: reverse ? destination : 0,
                    deviceID: pair.secondDevice,
                ),
                route.sample(
                    4,
                    minutes: 41,
                    east: reverse ? 0 : destination,
                    deviceID: pair.secondDevice,
                ),
            ])
        }
        #expect(journeys(destination: 2.02, reverse: false).count == 1)
        #expect(journeys(destination: 2.005, reverse: false).count == 2)
        #expect(journeys(destination: 20, reverse: true).count == 2)
    }

    @Test func tiedConflictingAnchorsCannotMakeImportOrderDecideTheJourney() {
        let conflict = route.sample(2, minutes: 20, east: 2900)
        let samples = pair.pending + pair.confirmed + [conflict]
        let forward = infer(samples, now: pair.now)
        #expect(infer(samples.reversed(), now: pair.now) == forward)
        #expect(forward.map(\.members.count) == [1, 1])
    }

    @Test func conflictingSpeedsAtOneDepartureAreOrderIndependent() {
        let departures = [150.0, 200.0].map { speed in
            route.sample(
                1,
                minutes: 0,
                east: 0,
                motion: LocationMotion(
                    speed: .init(metersPerSecond: speed, accuracyMetersPerSecond: 1),
                    altitude: nil,
                ),
            )
        }
        let samples = departures + pair.pending.dropFirst() + pair.confirmed
        let forward = infer(samples, now: pair.now)
        #expect(infer(samples.reversed(), now: pair.now) == forward)
        #expect(forward.map(\.members.count) == [1, 1])
    }

    @Test func conflictingCopyCannotBeIgnoredWhenOnlyOneRowIsUsable() {
        let samples = pair.pending + pair.confirmed
        let flights = FlightTrajectoryAnalyzer().analyze(samples: samples, now: pair.now)
        for copy in [
            route.sample(1, minutes: 0, east: 0, accuracy: 1001),
            route.sample(1, minutes: 0, east: 0, source: .manual),
        ] {
            for input in [samples + [copy], [copy] + samples] {
                let journeys = FlightJourneyReconciler.reconcile(
                    flights: flights,
                    samples: input,
                    now: pair.now,
                )
                #expect(journeys.count == 2)
            }
        }
    }

    @Test func aContradictionVetoesTheMatchOnlyWhenVisible() {
        let samples = pair.pending + pair.confirmed
        let flights = FlightTrajectoryAnalyzer().analyze(samples: samples, now: pair.now)
        let later = route.sample(11, minutes: 51, east: 900)
        let evidence = samples + [later]
        #expect(FlightJourneyReconciler
            .reconcile(flights: flights, samples: evidence, now: pair.now).count == 1)
        #expect(match(flights, evidence).count == 2)
        #expect(infer(samples + pair.conflictingFixes, now: pair.now).map(\.members.count) == [
            1,
            1,
        ])
    }

    @Test func aCoarseFixCanVetoImplausibleMotionAfterSubtractingUncertainty() {
        let samples = pair.pending + pair.confirmed
        let flights = FlightTrajectoryAnalyzer().analyze(samples: samples, now: pair.now)
        func journeys(east: Double, accuracy: Double) -> [FlightJourney] {
            let extra = route.sample(5, minutes: 21, east: east, accuracy: accuracy)
            return match(flights, samples + [extra])
        }
        // The other recorder is at 300 km one minute earlier. At 1,500 km/h
        // another 25 km is possible, plus the uncertainty of the two fixes.
        #expect(journeys(east: 325.5, accuracy: 1000).count == 1)
        #expect(journeys(east: 327, accuracy: 1000).count == 2)
        #expect(journeys(east: 327, accuracy: 1001).count == 1)
    }

    @Test func threeRecordersNeedAllThreePairwiseMatches() {
        let third = RecordingDeviceID(rawValue: route.sampleID(9002))
        let a = flight(route.device, [0 ... 40])
        let b = flight(pair.secondDevice, [0 ... 40])
        let c = flight(third, [0 ... 40])
        func evidence(thirdOrigin: Double) -> [LocationSample] {
            pair.pending + [
                route.sample(11, minutes: -1, east: 1.2, deviceID: pair.secondDevice),
                route.sample(12, minutes: 41, east: 600, deviceID: pair.secondDevice),
                route.sample(21, minutes: -2, east: thirdOrigin, deviceID: third),
                route.sample(22, minutes: 42, east: 600, deviceID: third),
            ]
        }
        let chain = evidence(thirdOrigin: 2.4)
        #expect(match([a, b], chain).count == 1)
        #expect(match([b, c], chain).count == 1)
        #expect(match([a, b, c], chain).map(\.members.count) == [1, 1, 1])
        let group = evidence(thirdOrigin: 1.5)
        let journeys = match([a, b, c], group)
        #expect(journeys.map(\.members.count) == [3])
        #expect(match([c, b, a], group.reversed()) == journeys)
    }

    @Test func legacyAndRepeatedDeparturesCannotBorrowAnotherRecorder() {
        let legacy = flight(nil, [0 ... 40])
        let first = flight(route.device, [0 ... 40])
        let repeated = flight(route.device, [5 ... 40])
        let other = flight(pair.secondDevice, [0 ... 40])
        let samples = pair.pending + pair.confirmed
        let legacySamples = [
            route.sample(41, minutes: 0, east: 0, deviceID: nil),
            route.sample(42, minutes: 40, east: 600, deviceID: nil),
        ]
        #expect(match([first, legacy], samples + legacySamples).count == 2)
        let separate = match([first, repeated, other], samples)
        #expect(separate.map(\.members.count) == [1, 1, 1])
        #expect(Set(separate.map(\.id)).count == 3)
        #expect(match([other, repeated, first], samples.reversed()) == separate)
    }

    private func infer(_ samples: [LocationSample], now: Date) -> [FlightJourney] {
        let flights = FlightTrajectoryAnalyzer().analyze(samples: samples, now: now)
        return FlightJourneyReconciler.reconcile(flights: flights, samples: samples, now: now)
    }

    /// Isolate matching thresholds from the detector's independent minimum distances.
    private func match(
        _ flights: [FlightAssessment],
        _ samples: [LocationSample],
    ) -> [FlightJourney] {
        FlightJourneyReconciler.reconcile(
            flights: flights,
            samples: samples,
            now: route.date(minutes: 100),
        )
    }

    private func period(_ minutes: ClosedRange<Double>) -> DateInterval {
        DateInterval(
            start: route.date(minutes: minutes.lowerBound),
            end: route.date(minutes: minutes.upperBound),
        )
    }

    private func flight(
        _ device: RecordingDeviceID?,
        _ periods: [ClosedRange<Double>],
        departure: Int = 700,
    ) -> FlightAssessment {
        let intervals = periods.map(period)
        let end = intervals[intervals.count - 1].end
        return FlightAssessment(
            id: .init(
                recordingSource: device.map(FlightAssessment.RecordingSource.device) ?? .legacy,
                departureSampleID: route.sampleID(departure),
            ),
            startedAt: intervals[0].start,
            lastObservationAt: end,
            lastFlightAt: end,
            airborneSampleIDs: [],
            groundSampleIDs: [],
            peakSpeedKMH: 900,
            progress: .completed(arrival: .observedGround(
                firstObservedAt: end,
                confirmedAt: end.addingTimeInterval(600),
            )),
            inferredEndpoints: [],
            supportedIntervals: intervals.map { .init(
                start: $0.start,
                end: $0.end,
                kind: .observedMotion,
            ) },
        )
    }
}
