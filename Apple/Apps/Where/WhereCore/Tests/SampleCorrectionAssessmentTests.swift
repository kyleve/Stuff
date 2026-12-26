import Foundation
import RegionKit
import SwiftData
import Testing
@_spi(Testing) @testable import WhereCore

struct SampleCorrectionAssessmentTests {
    private typealias F = SampleCorrectionAssessmentFixtures

    @Test func editsUseTimeThenIdentityAndProduceOneIssuePerDay() throws {
        let samples = [
            F.point(101, minutes: 0, longitude: -0.001),
            F.point(302, minutes: 5, longitude: 0.0005),
            F.point(103, minutes: 10, longitude: -0.001),
            F.point(202, minutes: 15, longitude: 0.0005),
            F.point(201, minutes: 15, longitude: 0.0005),
            F.point(104, minutes: 20, longitude: -0.001),
        ]
        for order in [samples, Array(samples.reversed())] {
            let reviews = F.reviews(order)
            #expect(reviews.count == 1)
            let proposal = try #require(reviews.first?.proposal)
            #expect(proposal.kind == .borderDrift)
            #expect(proposal.edits.map(\.sampleID) == [samples[1].id, samples[4].id, samples[3].id])
            let issue = SampleCorrectionIssue(proposal: proposal)
            #expect(issue.category == .borderDrift)
            #expect(issue.id == .borderDrift(day: proposal.day.day))
        }
    }

    @Test @MainActor func syncedDuplicateRowsApplyOneRevisionPerSample() async throws {
        let samples = FlightTrajectoryFixtures.turningFlight().samples
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let context = ModelContext(container)
        // Distinct synced records can carry the same logical sample identity.
        for sample in samples + samples {
            context.insert(SDLocationSample(value: sample, generationID: .initial))
        }
        try context.save()
        let store = SwiftDataStore(modelContainer: container)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            attributor: SampleCorrectionTestSupport.attribution,
            aggregator: SampleCorrectionTestSupport.aggregator,
            now: { FlightTrajectoryFixtures.date(minutes: 150) },
        )
        let day = CalendarDay(
            from: FlightTrajectoryFixtures.start,
            in: SampleCorrectionTestSupport.calendar,
        )
        let review = try await services.corrections.review(
            id: .flightDay(day: day),
            year: day.year,
            primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
            driftThresholdMeters: 1000,
        )
        let proposal = try #require(review?.proposal)
        try #require(proposal.edits.isEmpty == false)
        #expect(Set(proposal.edits.map(\.sampleID)).count == proposal.edits.count)
        guard case .applied = try await services.corrections.apply(proposal) else {
            Issue.record("Duplicate synced rows must not prevent the reviewed correction")
            return
        }
        let revisions = try await store.allSampleAttributionRevisions()
        #expect(revisions.count == proposal.edits.count)
        #expect(Set(revisions.map(\.sampleID)) == Set(proposal.edits.map(\.sampleID)))
        #expect(try await store.allSamples().count == samples.count * 2)
        #expect(try await services.reports.yearReport(for: day.year).days.first?.regions
            == proposal.resultingRegions)
    }

    @Test(arguments: [false, true])
    func duplicateRowsProduceOneEditPerSample(isFlight: Bool) throws {
        let samples = if isFlight {
            FlightTrajectoryFixtures.turningFlight().samples
        } else {
            [
                F.point(101, minutes: 0, longitude: -0.001),
                F.point(102, minutes: 5, longitude: 0.0005),
                F.point(103, minutes: 10, longitude: -0.001),
            ]
        }
        let attributor: any RegionAttributing = isFlight
            ? SampleCorrectionTestSupport.attribution : F.Boundary()
        let original = try #require(F.reviews(samples, attributor: attributor).first?.proposal)
        for duplicated in [samples + samples, Array((samples + samples).reversed())] {
            let review = try #require(F.reviews(duplicated, attributor: attributor).first)
            let proposal = try #require(review.proposal)
            #expect(proposal.edits == original.edits)
            #expect(proposal.resultingRegions == original.resultingRegions)
            #expect(Set(proposal.edits.map(\.sampleID)).count == proposal.edits.count)
            #expect(review.points.count == duplicated.count)
            #expect(proposal.evidence.history.rawSamples.count == duplicated.count)
        }
    }

    @Test(arguments: [120.0, 24 * 60 + 5, 48 * 60 + 5])
    func conflictingDuplicateRowsRemainUncorrected(conflictMinutes: Double) throws {
        let samples = [
            F.point(101, minutes: 0, longitude: -0.001),
            F.point(102, minutes: 5, longitude: 0.0005),
            F.point(103, minutes: 10, longitude: -0.001),
        ]
        let original = try #require(F.reviews(samples).first?.proposal)
        #expect(original.edits.map(\.sampleID) == [samples[1].id])
        let conflict = F.point(102, minutes: conflictMinutes, longitude: 1)
        let now = conflict.timestamp.addingTimeInterval(60)
        #expect(F.reviews(samples + [conflict], now: now).isEmpty)
        #expect(F.reviews([conflict] + samples, now: now).isEmpty)
    }

    @Test func boundaryCleanupNamesOnlyTheSupportedSampleAndRetainsDistantEvidence() throws {
        let samples = [
            F.point(101, minutes: 0, longitude: -0.001),
            F.point(102, minutes: 5, longitude: 0.0005),
            F.point(103, minutes: 10, longitude: -0.001),
            F.point(104, minutes: 120, longitude: 1),
        ]
        let proposal = try #require(F.reviews(samples).first?.proposal)
        #expect(proposal.edits == [.init(
            sampleID: samples[1].id,
            replacementRegions: [.california],
        )])
        #expect(proposal.resultingRegions == [.california, .other])
    }

    @Test func adjacentTrackedProvinceIsAlreadyResolved() throws {
        let fixture = CanadianAttributionFixture.self
        let west = fixture.ontarioSide
        let east = fixture.quebecSide
        let samples = [
            F.point(101, minutes: 0, longitude: west.longitude, latitude: west.latitude),
            F.point(102, minutes: 5, longitude: east.longitude, latitude: east.latitude),
            F.point(103, minutes: 10, longitude: west.longitude, latitude: west.latitude),
        ]
        let both = fixture.bothProvinces
        #expect(F.reviews(samples, attributor: both).isEmpty)
        let provinceOnly = fixture.ontarioOnly
        let proposal = try #require(F.reviews(samples, attributor: provinceOnly).first?.proposal)
        #expect(proposal.edits == [.init(
            sampleID: samples[1].id,
            replacementRegions: [.ontario],
        )])
    }

    @Test(arguments: [false, true])
    func boundaryNeedsIndependentBracketsOnBothSides(missingBefore: Bool) {
        let bracket = F.point(101, minutes: missingBefore ? 10 : 0, longitude: -0.001)
        let noise = F.point(102, minutes: 5, longitude: 0.0005)
        #expect(F.reviews([bracket, noise]).isEmpty)
    }

    @Test(arguments: [0.0, 11.0])
    func simultaneousOrDistantBracketsDoNotSupportDrift(minutes: Double) {
        let samples = [
            F.point(101, minutes: 20 - minutes, longitude: -0.001),
            F.point(102, minutes: 20, longitude: 0.0005),
            F.point(103, minutes: 20 + minutes, longitude: -0.001),
        ]
        #expect(F.reviews(samples).isEmpty)
    }

    @Test func differentDevicesCannotBracketBoundaryNoise() {
        let samples = [
            F.point(101, minutes: 0, longitude: -0.001, deviceID: nil),
            F.point(102, minutes: 5, longitude: 0.0005),
            F.point(103, minutes: 10, longitude: -0.001, deviceID: nil),
        ]
        #expect(F.reviews(samples).isEmpty)
    }

    @Test func fastTravelAndPoorPositionsDoNotBecomeBoundaryCleanup() {
        let before = F.point(101, minutes: 0, longitude: -1)
        let noise = F.point(102, minutes: 5, longitude: 0.0005)
        let after = F.point(103, minutes: 10, longitude: -1)
        #expect(F.reviews([before, noise, after]).isEmpty)
        let poor = F.point(104, minutes: 5, longitude: 0.0005, accuracy: 251)
        #expect(F.reviews([
            F.point(105, minutes: 0, longitude: -0.001),
            poor,
            F.point(106, minutes: 10, longitude: -0.001),
        ]).isEmpty)
    }

    @Test func nonGPSAndManualAssertionsKeepTheirContributions() throws {
        let samples = [
            F.point(101, minutes: 0, longitude: -0.001),
            F.point(102, minutes: 5, longitude: 0.0005),
            F.point(103, minutes: 10, longitude: -0.001),
            F.point(104, minutes: 6, longitude: 0.0005, source: .manual),
        ]
        let day = CalendarDay(from: samples[0].timestamp, in: SampleCorrectionTestSupport.calendar)
        let manual = DayPresence(day: day, regions: [.newYork])
        let proposal = try #require(F.reviews(samples, manuals: [manual]).first?.proposal)
        #expect(proposal.edits.map(\.sampleID) == [samples[1].id])
        #expect(proposal.resultingRegions == [.california, .newYork, .other])
        #expect(F.reviews(
            samples,
            manuals: [DayPresence(day: day, regions: [.newYork], isAuthoritative: true)],
        ).isEmpty)
    }

    @Test func pendingFlightHoldsAllAutomaticCleanupUntilArrival() throws {
        let trace = FlightTrajectoryFixtures.turningFlight()
        for now in [trace.lastCruiseAt, trace.firstGroundAt] {
            let review = try #require(F.reviews(
                trace.samples.filter { $0.timestamp <= now },
                attributor: SampleCorrectionTestSupport.attribution,
                now: now,
            ).first)
            #expect(review.isPending)
            #expect(review.proposal == nil)
        }
        let ready = try #require(F.reviews(
            trace.samples,
            attributor: SampleCorrectionTestSupport.attribution,
        ).first?.proposal)
        #expect(ready.resultingRegions.contains(.california))
        #expect(ready.resultingRegions.contains(.newYork))
        #expect(ready.resultingRegions.contains(.other)) // Independent departure noise survives.
        #expect(!ready.edits.contains { $0.sampleID == trace.departureNoiseID })
    }

    @Test(arguments: [false, true])
    func completedLaterTripRemainsCorrectable(laterStartsWithTransition: Bool) throws {
        let trace = FlightTrajectoryFixtures.separatedFlights(
            laterStartsWithTransition: laterStartsWithTransition,
        )
        let reviews = F.reviews(
            trace.samples,
            attributor: SampleCorrectionTestSupport.attribution,
            now: trace.readyAt,
        )
        let calendar = SampleCorrectionTestSupport.calendar
        let earlierDay = CalendarDay(from: trace.earlierLastObservationAt, in: calendar)
        let laterDay = CalendarDay(from: trace.readyAt, in: calendar)
        let earlier = try #require(reviews.first { $0.day.day == earlierDay })
        #expect(earlier.isPending)
        #expect(earlier.proposal == nil)
        let later = try #require(reviews.first { $0.day.day == laterDay })
        #expect(!later.isPending)
        #expect(later.flights.count == 1)
        let proposal = try #require(later.proposal)
        #expect(!proposal.edits.isEmpty)
        #expect(Set(proposal.edits.map(\.sampleID)) == later.flight?.airborneSampleIDs)
    }

    @Test(arguments: [false, true], [false, true])
    func completedFlightOnAMixedDayRemainsCorrectable(
        pendingFirst: Bool,
        separateDevices: Bool,
    ) throws {
        let trace = FlightTrajectoryFixtures.mixedFlights(
            pendingFirst: pendingFirst,
            separateDevices: separateDevices,
        )
        let reviews = F.reviews(
            trace.samples,
            attributor: SampleCorrectionTestSupport.attribution,
            now: trace.readyAt,
        )
        try #require(reviews.count == 1)
        let review = reviews[0]
        #expect(review.flights.count == 2)
        #expect(review.flights.count(where: \.isPending) == 1)
        let proposal = try #require(review.proposal)
        #expect(Set(proposal.edits.map(\.sampleID)) == trace.completedAirborneSampleIDs)
        #expect(Set(proposal.edits.map(\.sampleID)).isDisjoint(with: trace.pendingSampleIDs))
        #expect(proposal.resultingRegions.contains(.other))
        #expect(review.flight?.isPending == false)
    }

    @Test(arguments: [false, true])
    func resumedGPSDoesNotExtendPendingTravel(secondDevice: Bool) throws {
        let trace = FlightTrajectoryFixtures.turningFlight()
        let flight = trace.samples.filter { $0.timestamp <= trace.firstGroundAt }
        let other = SampleCorrectionTestSupport.editingDevice.id
        let middle = F.point(
            100,
            minutes: 1450,
            longitude: 0,
            deviceID: secondDevice ? other : FlightTrajectoryFixtures.device,
        )
        let last = F.point(101, minutes: 2900, longitude: 13)
        let samples = flight + [middle, last]
        for input in [samples, Array(samples.reversed())] {
            let reviews = F.reviews(input, now: last.timestamp)
            #expect(reviews.map(\.day.day) == [CalendarDay(year: 2026, month: 1, day: 1)])
            let review = try #require(reviews.first)
            #expect(review.isPending)
            #expect(review.flight?.lastObservationAt == last.timestamp)
            #expect(review.proposal == nil)
        }
    }

    @Test func hiddenWaitKeepsBoundaryCleanupSuppressed() {
        let other = SampleCorrectionTestSupport.editingDevice.id
        let drift = [
            F.point(11, minutes: 1440, longitude: -0.001, deviceID: other),
            F.point(12, minutes: 1445, longitude: 0.0005, deviceID: other),
            F.point(13, minutes: 1450, longitude: -0.001, deviceID: other),
        ]
        let last = FlightTrajectoryFixtures.sample(4, minutes: 2900, east: 150)
        let flight = [
            FlightTrajectoryFixtures.sample(1, minutes: 0, east: 0),
            FlightTrajectoryFixtures.sample(2, minutes: 5, east: 75),
            FlightTrajectoryFixtures.sample(3, minutes: 10, east: 150),
            last,
        ]
        #expect(F.reviews(drift, now: last.timestamp).first?.proposal?.edits
            .map(\.sampleID) == [drift[1].id])
        let reviews = F.reviews(drift + flight, now: last.timestamp)
        #expect(reviews.count == 1)
        #expect(reviews.first?.isPending == true)
        #expect(reviews.first?.flight?.lastObservationAt == last.timestamp)
    }

    @Test func overnightWaitRespectsYearAndSkipsFollowingOrdinaryDay() throws {
        let samples = [
            FlightTrajectoryFixtures.sample(1, minutes: -5, east: 0),
            FlightTrajectoryFixtures.sample(2, minutes: 0, east: 70),
            FlightTrajectoryFixtures.sample(3, minutes: 5, east: 140),
            FlightTrajectoryFixtures.sample(4, minutes: 1450, east: 140),
        ]
        let now = FlightTrajectoryFixtures.date(minutes: 1500)
        let reviews = F.reviews(samples, now: now)
        #expect(reviews.map(\.day.day) == [CalendarDay(year: 2026, month: 1, day: 1)])
        let pending = try #require(reviews.first?.flight)
        #expect(pending.isPending)
        #expect(pending.startedAt == samples[0].timestamp)
    }

    @Test func completedTripKeepsItsEditsAndHiddenPendingEvidence() throws {
        let other = SampleCorrectionTestSupport.editingDevice.id
        let samples = [
            FlightTrajectoryFixtures.sample(1, minutes: 0, east: 0),
            FlightTrajectoryFixtures.sample(2, minutes: 5, east: 75),
            FlightTrajectoryFixtures.sample(3, minutes: 10, east: 150),
            FlightTrajectoryFixtures.sample(4, minutes: 2900, east: 150),
            FlightTrajectoryFixtures.sample(5, minutes: 1440, east: 0, deviceID: other),
            FlightTrajectoryFixtures.sample(6, minutes: 1445, east: 75, deviceID: other),
            FlightTrajectoryFixtures.sample(7, minutes: 1450, east: 150, deviceID: other),
            FlightTrajectoryFixtures.sample(8, minutes: 1455, east: 150, deviceID: other),
            FlightTrajectoryFixtures.sample(9, minutes: 1460, east: 150, deviceID: other),
        ]
        let reviews = F.reviews(samples, now: FlightTrajectoryFixtures.date(minutes: 2900))
        let review = try #require(reviews.first { $0.day.day == CalendarDay(
            year: 2026,
            month: 1,
            day: 2,
        ) })
        let proposal = try #require(review.proposal)
        #expect(proposal.edits.map(\.sampleID) == [samples[5].id])
        let includesPending = proposal.evidence.flights.contains(where: \.isPending)
        #expect(includesPending)
        #expect(review.flights.count == 1)
        #expect(review.flight?.id.recordingSource == .device(other))
        #expect(review.dismissingProposal() == nil)
    }

    @Test func historicalSilenceStaysPendingWithoutAnActionableProposal() throws {
        let trace = FlightTrajectoryFixtures.turningFlight()
        let review = try #require(F.reviews(
            trace.samples.filter { $0.timestamp <= trace.lastCruiseAt },
            attributor: SampleCorrectionTestSupport.attribution,
            now: trace.readyAt.addingTimeInterval(90 * 24 * 60 * 60),
        ).first)
        #expect(review.isPending)
        #expect(review.flight?.progress == .awaitingArrival)
        #expect(review.proposal == nil)
    }

    @Test func authoritativeManualKeepsFlightInformational() throws {
        let trace = FlightTrajectoryFixtures.turningFlight()
        let day = CalendarDay(
            from: trace.samples[0].timestamp,
            in: SampleCorrectionTestSupport.calendar,
        )
        let review = try #require(F.reviews(
            trace.samples,
            manuals: [DayPresence(day: day, regions: [.ontario], isAuthoritative: true)],
            attributor: SampleCorrectionTestSupport.attribution,
        ).first)
        #expect(review.proposal == nil)
        #expect(review.day.regions == [.ontario])
        guard case .completed = review.state
        else { Issue.record("Expected completed informational flight"); return }
    }
}
