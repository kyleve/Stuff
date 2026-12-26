import Foundation
import RegionKit
import Testing
@testable import WhereCore

struct GPSCorrectionReviewTests {
    @Test func conflictingDepartureIdentitiesDoNotSwapArrivalRegions() throws {
        let route = FlightTrajectoryFixtures.self
        let samples = [
            route.sample(1, minutes: 0, east: 0),
            route.sample(2, minutes: 5, east: 75),
            route.sample(3, minutes: 10, east: 150),
            route.sample(4, minutes: 15, east: 150),
            route.sample(5, minutes: 20, east: 150),
            route.sample(1, minutes: 180, east: 150),
            route.sample(6, minutes: 185, east: 225),
            route.sample(7, minutes: 190, east: 300),
            route.sample(8, minutes: 195, east: 300),
            route.sample(9, minutes: 200, east: 300),
        ]
        let review = try #require(SampleCorrectionAssessmentFixtures.reviews(
            samples,
            attributor: SampleCorrectionTestSupport.SparseLayoverRegions(),
        ).first)
        try #require(review.flights.count == 2)
        #expect(review.flights[0].id == review.flights[1].id)
        #expect(review.flights.map { review.flightRegions(for: $0).arrival } == [
            .ontario,
            .newYork,
        ])
    }

    @Test func overnightFlightKeepsBothRegionsButOnlyTodaysPointsAndEdits() throws {
        let trace = FlightTrajectoryFixtures.turningFlight()
        let offset: TimeInterval = 23 * 3600
        let samples = trace.samples.map {
            FlightTrajectoryFixtures.replacing(
                $0,
                timestamp: $0.timestamp.addingTimeInterval(offset),
            )
        }
        let reviews = SampleCorrectionAssessmentFixtures.reviews(
            samples,
            attributor: SampleCorrectionTestSupport.attribution,
            now: trace.readyAt.addingTimeInterval(offset),
        )
        try #require(reviews.count == 2)
        for review in reviews {
            let flight = try #require(review.flight)
            let regions = review.flightRegions(for: flight)
            #expect(regions.departure == .california)
            #expect(regions.arrival == .newYork)
            #expect(regions.distinctRegions == [.california, .newYork])
            let daySamples = samples.filter {
                CalendarDay(from: $0.timestamp, in: SampleCorrectionTestSupport.calendar)
                    == review.day.day
            }
            #expect(review.points.map(\.sample) == daySamples)
            let edits = try #require(review.proposal?.edits)
            #expect(Set(edits.map(\.sampleID)) == flight.airborneSampleIDs
                .intersection(daySamples.map(\.id)))
        }
    }

    @Test(arguments: [0.0, 2.0])
    func departureDoesNotBorrowAnEarlierStop(east: Double) throws {
        let samples = [
            FlightTrajectoryFixtures.sample(91, minutes: 0, east: 150),
            FlightTrajectoryFixtures.sample(92, minutes: 5, east: 150),
            FlightTrajectoryFixtures.sample(93, minutes: 10, east: 150),
            FlightTrajectoryFixtures.sample(1, minutes: 240, east: east),
            FlightTrajectoryFixtures.sample(2, minutes: 245, east: 75),
            FlightTrajectoryFixtures.sample(3, minutes: 250, east: 150),
        ]
        let review = try #require(SampleCorrectionAssessmentFixtures.reviews(
            samples,
            attributor: SampleCorrectionTestSupport.SparseLayoverRegions(),
        ).first)
        let flight = try #require(review.flight)
        let regions = review.flightRegions(for: flight)
        #expect(regions.departure == (east == 0 ? .california : nil))
        #expect(regions.arrival == nil)
    }

    @Test func aStopTheFollowingDayCannotIdentifyTheArrivalRegion() throws {
        // The sparse flight reaches New York. Only the next day's stop in
        // Ontario lasts long enough to confirm that the trip ended.
        let samples = Array(FlightTrajectoryFixtures.sparseFlight().prefix(4)) + [
            FlightTrajectoryFixtures.sample(91, minutes: 1715, east: 150),
            FlightTrajectoryFixtures.sample(92, minutes: 1720, east: 150),
            FlightTrajectoryFixtures.sample(93, minutes: 1725, east: 150),
        ]
        let review = try #require(SampleCorrectionAssessmentFixtures.reviews(
            samples,
            attributor: SampleCorrectionTestSupport.SparseLayoverRegions(),
            now: FlightTrajectoryFixtures.date(minutes: 1725),
        ).first)
        let flight = try #require(review.flight)
        try #require(flight.progress.arrival?.isTimingUncertain == true)
        let regions = review.flightRegions(for: flight)
        #expect(regions.departure == .california)
        #expect(regions.arrival == nil)
    }

    @Test func pendingFlightDoesNotBorrowALandingFromAnotherDevice() throws {
        let trace = FlightTrajectoryFixtures.mixedFlights(pendingFirst: true, separateDevices: true)
        let review = try #require(SampleCorrectionAssessmentFixtures.reviews(
            trace.samples,
            attributor: SampleCorrectionTestSupport.SparseLayoverRegions(),
            now: trace.readyAt,
        ).first)
        let pending = try #require(review.flights.first { $0.isPending })
        let completed = try #require(review.flight)
        let regions = review.flightRegions(for: pending)
        #expect(regions.departure == .california)
        #expect(regions.arrival == nil)
        #expect(regions.distinctRegions == [.california])
        #expect(review.flightRegions(for: completed).distinctRegions == [.ontario, .newYork])
        #expect(review.dismissingProposal()?.flightRegions(for: pending) == regions)
    }

    @Test func endpointRolesSurviveMissingAmbiguousAndRepeatedRegions() throws {
        let trace = FlightTrajectoryFixtures.sparseLayover()
        let review = try #require(SampleCorrectionAssessmentFixtures.reviews(
            trace.samples,
            attributor: SampleCorrectionTestSupport.SparseLayoverRegions(),
            now: trace.readyAt,
        ).first)
        let flight = try #require(review.flight)
        #expect(review.flightRegions(for: flight).distinctRegions == [.california, .newYork])

        func regions(
            departure: Set<Region>,
            arrival: Set<Region>,
        ) -> GPSCorrectionReview.FlightRegions {
            let points = review.points.map { point in
                let regions: Set<Region> = if point.sample.id == flight.id.departureSampleID {
                    departure
                } else if flight.groundSampleIDs.contains(point.sample.id) {
                    arrival
                } else {
                    [.ontario]
                }
                return SampleCorrectionPoint(sample: point.sample, regions: regions)
            }
            return GPSCorrectionReview(
                id: review.id,
                day: review.day,
                points: points,
                state: review.state,
            ).flightRegions(for: flight)
        }

        let reversed = regions(departure: [.newYork], arrival: [.california])
        #expect(reversed.distinctRegions == [.newYork, .california])
        let same = regions(departure: [.newYork], arrival: [.newYork])
        #expect(same.departure == .newYork)
        #expect(same.arrival == .newYork)
        #expect(same.distinctRegions == [.newYork])
        #expect(regions(departure: [], arrival: [.other]).distinctRegions.isEmpty)
        let missingOrAmbiguous: [Set<Region>] = [[], [.newYork, .california]]
        for departure in missingOrAmbiguous {
            let arrivalOnly = regions(departure: departure, arrival: [.france])
            #expect(arrivalOnly.departure == nil)
            #expect(arrivalOnly.arrival == .france)
            #expect(arrivalOnly.distinctRegions == [.france])
        }
    }

    @Test(arguments: [false, true])
    func dismissingAMixedReviewRetainsPendingEvidence(pendingFirst: Bool) throws {
        let trace = FlightTrajectoryFixtures.mixedFlights(
            pendingFirst: pendingFirst,
            separateDevices: false,
        )
        let review = try #require(SampleCorrectionAssessmentFixtures.reviews(
            trace.samples,
            attributor: SampleCorrectionTestSupport.attribution,
            now: trace.readyAt,
        ).first)
        try #require(review.proposal != nil)

        let dismissed = try #require(review.dismissingProposal())

        #expect(dismissed.id == review.id)
        #expect(dismissed.day == review.day)
        #expect(dismissed.points == review.points)
        #expect(dismissed.flights == review.flights)
        #expect(dismissed.isPending)
        #expect(dismissed.flight?.isPending == true)
        #expect(dismissed.proposal == nil)
        #expect(dismissed.dismissingProposal() == dismissed)
    }
}
