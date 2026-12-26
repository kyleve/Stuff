import Foundation
import RegionKit
import Testing
@_spi(Testing) import WhereCore
@testable import WhereUI

struct FlightReviewPresentationTests {
    @Test func sameSecondReadingsKeepDistinctRoutesAndOnlyConfirmedActions() throws {
        let scan = PreviewSupport.pairedFlightScan(ready: true)
        let review = try #require(scan.reviews.first)
        let display = FlightReviewPresentation(review: review, journeys: scan.journeys)
        let remote = FlightAssessment.RecordingSource.device(PreviewSupport.secondFlightDevice)
        let local = FlightAssessment.RecordingSource.device(CurrentRecordingDevice.preview.id)
        #expect(display.journeys.count == 1)
        #expect(display.recordingSources == [local, remote])
        #expect(display.editedSources == [remote])
        #expect(display.editedPoints.allSatisfy { $0.recordingSource == remote })
        let proposal = try #require(review.proposal)
        #expect(proposal.resultingRegions == [.california, .newYork, .other])
        #expect(review.pointCorrections.allSatisfy { $0.resultingRegions.contains(.other) })
        #expect(Set(display.editedPoints.map(\.sample.id)) == Set(proposal.edits.map(\.sampleID)))
        let edit = try #require(display.editedPoints.first)
        let sameSecond = display.recordedPoints.filter {
            $0.point.sample.timestamp == edit.sample.timestamp
        }
        #expect(Set(sameSecond.map(\.point.recordingSource)) == [local, remote])
        #expect(sameSecond.compactMap(\.correction).map(\.sampleID) == [edit.sample.id])
        #expect(Set(display.map.routes.map(\.id)) == [local, remote])
        for route in display.map.routes {
            #expect(route.coordinates == review.points.filter {
                $0.recordingSource == route.id
            }.map(\.sample.coordinate))
        }
    }

    @Test func anAdjacentDayMemberSuppliesStatusWithoutAddingPointsOrEdits() throws {
        let scan = PreviewSupport.pairedFlightScan()
        let local = PreviewSupport.flightReview(state: .waiting)
        let completed = try #require(scan.completedFlights.first)
        let journey = FlightJourney(members: local.flights + [completed])
        let display = FlightReviewPresentation(review: local, journeys: [journey])
        #expect(display.journeys.first?.isPending == false)
        #expect(display.recordingSources.contains(completed.id.recordingSource))
        #expect(display.map.routes.count == 1)
        #expect(display.recordedPoints.map(\.id) == local.points.map(\.sample.id))
        #expect(display.editedSources.isEmpty)
        #expect(display.recordedPoints.compactMap(\.correction).isEmpty)
    }

    @Test func uncertainArrivalPreviewOffersOnlySupportedPoints() throws {
        let review = PreviewSupport.flightReview(state: .uncertainArrival)
        let flight = try #require(review.flight)
        #expect(flight.progress.arrival?.isTimingUncertain == true)
        let proposal = try #require(review.proposal)
        #expect(Set(proposal.edits.map(\.sampleID)) == flight.airborneSampleIDs)
        #expect(Set(review.pointCorrections.map(\.sampleID)) == flight.airborneSampleIDs)
    }

    @Test func pointRowsRetainInferenceAndRestoreActionsWithoutDuplicateIdentities() throws {
        let review = PreviewSupport.flightReview(state: .completed)
        let flight = try #require(review.flight)
        let sampleID = review.points[1].sample.id
        let inferred = FlightAssessment(
            id: flight.id,
            startedAt: flight.startedAt,
            lastObservationAt: flight.lastObservationAt,
            lastFlightAt: flight.lastFlightAt,
            airborneSampleIDs: flight.airborneSampleIDs,
            groundSampleIDs: flight.groundSampleIDs,
            peakSpeedKMH: flight.peakSpeedKMH,
            progress: flight.progress,
            inferredEndpoints: [.init(
                sampleID: sampleID,
                reason: .recordingGap(duration: 14400, averageSpeedKMH: 740),
            )],
            supportedIntervals: [.init(
                start: flight.startedAt,
                end: flight.lastFlightAt,
                kind: .observedMotion,
            )],
        )
        let duplicated = GPSCorrectionReview(
            id: review.id,
            day: review.day,
            points: review.points + review.points,
            state: .completed(inferred),
            pointCorrections: review.pointCorrections,
        )
        let display = FlightReviewPresentation(review: duplicated)
        #expect(display.recordedPoints.count == review.points.count)
        let point = try #require(display.recordedPoints.first { $0.id == sampleID })
        #expect(point.evidence == .inferred(.recordingGap(duration: 14400, averageSpeedKMH: 740)))
        #expect(point.point.regions.isEmpty)
        #expect(point.correction?.action == .restoreGPS)
        #expect(point.map.pins.map(\.point.coordinate) == [point.point.sample.coordinate])
        #expect(point.map.pins.map(\.point.attribution) == [.excluded])
        #expect(point.map.routes.isEmpty)
    }

    @Test func correctedAirborneObservationsStayOnTheRoute() {
        let review = PreviewSupport.flightReview(state: .completed)
        let display = FlightReviewPresentation(review: review)
        #expect(review.points.contains { $0.regions.isEmpty })
        #expect(display.map.routes.count == 1)
        #expect(display.map.routes.first?.coordinates == review.points.map(\.sample.coordinate))
        #expect(display.map.pins.count == review.points.count)
        #expect(display.map.pins.contains { $0.point.attribution == .excluded })
    }

    @Test func deviceTracksAndManualAssertionsNeverJoin() {
        let original = PreviewSupport.flightReview(state: .ready)
        let remote = LocationSample(
            timestamp: original.points[0].sample.timestamp,
            coordinate: Coordinate(latitude: 1, longitude: 2),
            horizontalAccuracy: 10,
            source: .gpsVisit,
            recordingDeviceID: RecordingDeviceID(rawValue: UUID()),
        )
        let manual = LocationSample(
            timestamp: remote.timestamp,
            coordinate: Coordinate(latitude: 3, longitude: 4),
            horizontalAccuracy: 10,
            source: .manual,
        )
        let review = GPSCorrectionReview(
            id: original.id,
            day: original.day,
            points: original.points + [
                SampleCorrectionPoint(
                    sample: remote,
                    regions: [.other],
                ),
                SampleCorrectionPoint(
                    sample: manual,
                    regions: [.other],
                ),
            ],
            state: original.state,
            flights: original.flights,
        )
        let display = FlightReviewPresentation(review: review)
        #expect(display.map.routes.count == 2)
        #expect(!display.map.routes.flatMap(\.coordinates).contains(manual.coordinate))
        #expect(display.map.routes.contains { $0.coordinates == [remote.coordinate] })
    }
}
