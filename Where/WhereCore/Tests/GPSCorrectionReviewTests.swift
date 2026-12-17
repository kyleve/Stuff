import Foundation
import RegionKit
import Testing
@testable import WhereCore

struct GPSCorrectionReviewTests {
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
            #expect(review.flightRegions(for: flight) == [.california, .newYork])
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
        #expect(review.flightRegions(for: flight) == (east == 0 ? [.california] : []))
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
        #expect(review.flightRegions(for: pending) == [.california])
        #expect(review.flightRegions(for: completed) == [.ontario, .newYork])
        #expect(review.dismissingProposal()?.flightRegions(for: pending) == [.california])
    }

    @Test func endpointArtworkUsesOnlyUnambiguousEffectiveAttribution() throws {
        let trace = FlightTrajectoryFixtures.sparseLayover()
        let review = try #require(SampleCorrectionAssessmentFixtures.reviews(
            trace.samples,
            attributor: SampleCorrectionTestSupport.SparseLayoverRegions(),
            now: trace.readyAt,
        ).first)
        let flight = try #require(review.flight)
        #expect(review.flightRegions(for: flight) == [.california, .newYork])

        func regions(departure: Set<Region>, arrival: Set<Region>) -> [Region] {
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

        #expect(regions(departure: [.newYork], arrival: [.california]) == [.newYork, .california])
        #expect(regions(departure: [.newYork], arrival: [.newYork]) == [.newYork])
        #expect(regions(departure: [], arrival: [.other]).isEmpty)
        #expect(regions(departure: [.newYork, .california], arrival: [.france]) == [.france])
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
