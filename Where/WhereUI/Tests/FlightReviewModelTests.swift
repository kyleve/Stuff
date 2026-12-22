import Foundation
import RegionKit
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct FlightReviewModelTests {
    @Test func pointConfirmationAppliesAndRestoresWithoutClosingTheReview() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let report = YearReportModel(
            services: FlightReviewTestSupport.services(store: store, now: now),
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await report.refresh()
        await report.rescanForIssues()
        let review = try #require(report.correctionReviews.first)
        let model = FlightReviewModel(review: review, report: report)
        let include = try #require(review.pointCorrections.first)
        model.selectPointCorrection(include)
        #expect(model.isConfirmingPointCorrection)
        // SwiftUI dismisses a confirmation before its asynchronous action resumes.
        model.isConfirmingPointCorrection = false
        let stamp = ResolutionStamp(report: report)
        let submission = try #require(stamp.action(for: review.id).submit())
        await model.applyPointCorrection(include, submission: submission)
        #expect(model.saveState == .pointApplied)
        #expect(stamp.ready == nil)
        #expect(model.review != nil)
        #expect(model.canEditPoints)
        let revisions = try await store.allSampleAttributionRevisions()
        #expect(revisions.count == 1)
        #expect(revisions.first?.sampleID == include.sampleID)
        let restore = try #require(model.recordedPoints.first { $0.id == include.sampleID }?
            .correction)
        #expect(restore.action == .restoreGPS)
        model.selectPointCorrection(restore)
        await model.applyPointCorrection(restore)
        #expect(model.saveState == .pointApplied)
        #expect(try await store.allSampleAttributionRevisions().count == 2)
        #expect(model.recordedPoints.first { $0.id == include.sampleID }?.correction?
            .action == .includeInFlight)
    }

    @Test func pointCorrectionKeepsChangedEvidenceOpenForReview() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let report = YearReportModel(
            services: FlightReviewTestSupport.services(store: store, now: now),
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await report.refresh()
        await report.rescanForIssues()
        let review = try #require(report.correctionReviews.first)
        let model = FlightReviewModel(review: review, report: report)
        let correction = try #require(review.pointCorrections.first)
        model.selectPointCorrection(correction)
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: FlightReviewTestSupport.date(hour: 17.75),
                coordinate: FlightReviewTestSupport.destination,
                horizontalAccuracy: 20,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }
        await model.applyPointCorrection(correction)
        #expect(model.saveState == .refreshed)
        #expect(model.review != review)
        #expect(model.pointConfirmation == nil)
        #expect(try await store.allSampleAttributionRevisions().isEmpty)
    }

    @Test(arguments: [false, true])
    func pointDecisionsKeepDismissedProposalsHidden(changedEvidence: Bool) async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seedMixedFlights(into: store)
        await report.refresh()
        await report.rescanForIssues()
        let initial = try #require(report.correctionReviews.first)
        #expect(initial.proposal != nil)
        #expect(initial.flights.contains { $0.isPending })
        try await services.journal.dismissIssue(id: initial.id)
        await report.rescanForIssues()
        let dismissed = try #require(report.correctionReviews.first)
        #expect(dismissed.proposal == nil)
        let model = FlightReviewModel(review: dismissed, report: report)
        let include = try #require(dismissed.pointCorrections.first)
        model.selectPointCorrection(include)
        if changedEvidence {
            try await store.perform {
                try await store.add(sample: LocationSample(
                    timestamp: FlightReviewTestSupport.date(hour: 17.75),
                    coordinate: FlightReviewTestSupport.destination,
                    horizontalAccuracy: 20,
                    source: .gpsSignificantChange,
                    recordingDeviceID: CurrentRecordingDevice.preview.id,
                ))
            }
        }

        await model.applyPointCorrection(include)

        #expect(model.saveState == (changedEvidence ? .refreshed : .pointApplied))
        #expect(model.pointConfirmation == nil)
        #expect(model.canApply == false)
        #expect(model.review?.isPending == true)
        #expect(model.review == report.correctionReviews.first { $0.id == initial.id })
        #expect(try await store.allSampleAttributionRevisions().count == (changedEvidence ? 0 : 1))
        if !changedEvidence {
            let restore = try #require(model.recordedPoints.first { $0.id == include.sampleID }?
                .correction)
            #expect(restore.action == .restoreGPS)
            await model.applyPointCorrection(restore)
            #expect(model.saveState == .pointApplied)
            #expect(model.canApply == false)
            #expect(model.review?.isPending == true)
            #expect(model.review == report.correctionReviews.first { $0.id == initial.id })
            #expect(try await store.allSampleAttributionRevisions().count == 2)
        }
    }

    @Test func anUpdatedScanDismissesTheOldPointConfirmation() throws {
        let review = PreviewSupport.flightReview(state: .ready)
        let model = FlightReviewModel(
            review: review,
            report: PreviewSupport.loadedYearReportModel(),
        )
        try model.selectPointCorrection(#require(review.pointCorrections.first))
        #expect(model.isConfirmingPointCorrection)
        model.receive(PreviewSupport.flightScan(state: .completed))
        #expect(model.pointConfirmation == nil)
        #expect(model.saveState == .refreshed)
    }

    @Test func duplicateSyncedPointsDisplayOneRowPerEdit() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let report = YearReportModel(
            services: FlightReviewTestSupport.services(store: store, now: now),
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await report.refresh()
        await report.rescanForIssues()
        let review = try #require(report.correctionReviews.first { $0.proposal != nil })
        let proposal = try #require(review.proposal)
        let duplicated = GPSCorrectionReview(
            id: review.id,
            day: review.day,
            points: Array(review.points.reversed()) + review.points,
            state: review.state,
            flights: review.flights,
        )
        let model = FlightReviewModel(review: duplicated, report: report)

        let displayed = model.editedPoints
        #expect(displayed.count == proposal.edits.count)
        #expect(Set(displayed.map(\.sample.id)) == Set(proposal.edits.map(\.sampleID)))
        #expect(displayed.map(\.sample.timestamp) == displayed.map(\.sample.timestamp).sorted())
        #expect(model.editedPoints == displayed)
        #expect(model.review?.points == duplicated.points)
    }

    @Test func pendingFlightCannotApply() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 16.5)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: false)
        await report.refresh()
        await report.rescanForIssues()
        let review = try #require(report.correctionReviews.first)
        let model = FlightReviewModel(review: review, report: report)

        #expect(!model.canApply)
        await model.apply()
        #expect(model.saveState == .idle)
        #expect(try await store.allSampleAttributionRevisions().isEmpty)
    }

    @Test func mixedReviewOffersOnlyCompletedEditsAndRetainsPendingInformation() throws {
        let review = PreviewSupport.mixedFlightReview()
        let pendingFlight = review.flights.first(where: \.isPending)
        let pending = try #require(pendingFlight)
        let model = FlightReviewModel(
            review: review,
            report: PreviewSupport.loadedYearReportModel(),
        )

        #expect(model.canApply)
        #expect(Set(model.editedPoints.map(\.sample.id))
            .isDisjoint(with: pending.airborneSampleIDs))

        let informational = try #require(review.dismissingProposal())
        model.receive(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [informational],
            completedFlights: [],
            nextReassessmentAt: nil,
        ))

        #expect(model.canApply == false)
        #expect(model.review?.isPending == true)
        #expect(model.review?.flights == review.flights)
    }

    @Test func lateEvidenceRefreshesReviewInsteadOfReportingSuccess() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await report.refresh()
        await report.rescanForIssues()
        let review = try #require(report.correctionReviews.first { $0.proposal != nil })
        let model = FlightReviewModel(review: review, report: report)
        let late = LocationSample(
            timestamp: FlightReviewTestSupport.date(hour: 17.75),
            coordinate: FlightReviewTestSupport.destination,
            horizontalAccuracy: 20,
            source: .gpsSignificantChange,
            recordingDeviceID: CurrentRecordingDevice.preview.id,
        )
        try await store.perform { try await store.add(sample: late) }

        await model.apply()

        #expect(model.saveState == .refreshed)
        #expect(model.review != review)
        #expect(try await store.allSampleAttributionRevisions().isEmpty)
    }

    @Test func appliesReviewedSamplesAndRefreshesScene() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await report.refresh()
        await report.rescanForIssues()
        let review = try #require(report.correctionReviews.first { $0.proposal != nil })
        let proposal = try #require(review.proposal)
        let model = FlightReviewModel(review: review, report: report)

        let stamp = ResolutionStamp(report: report)
        let submission = try #require(stamp.action(for: review.id).submit())
        await model.apply(submission: submission)

        #expect(model.saveState == .applied)
        #expect(!model.canApply)
        #expect(try await store.allSampleAttributionRevisions().count == proposal.edits.count)
        #expect(report.correctionReviews.allSatisfy { $0.proposal == nil })
        // The March fixture still has missing days. A later passive clear
        // cannot earn a stamp for the applied flight correction.
        #expect(report.dataIssueCount > 0)
        report.setDataIssueScan(ResolutionTestSupport.scan())
        #expect(stamp.ready == nil)
    }

    @Test func failedApplyKeepsTheReviewedProposalVisible() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await report.refresh()
        await report.rescanForIssues()
        let review = try #require(report.correctionReviews.first { $0.proposal != nil })
        let model = FlightReviewModel(review: review, report: report)
        await store.failSamples()

        let stamp = ResolutionStamp(report: report)
        let submission = try #require(stamp.action(for: review.id).submit())
        await model.apply(submission: submission)
        report.setDataIssueScan(ResolutionTestSupport.scan())
        #expect(stamp.ready == nil)

        guard case .failed = model.saveState else {
            Issue.record("Expected an observable correction failure")
            return
        }
        #expect(model.review == review)
        #expect(model.canApply)
        #expect(try await store.allSampleAttributionRevisions().isEmpty)
    }

    @Test func openReviewReceivesArrivalAndRevokedCorrection() {
        let report = PreviewSupport.loadedYearReportModel()
        let pending = PreviewSupport.flightReview(state: .flightLikely)
        let ready = PreviewSupport.flightReview(state: .ready)
        let model = FlightReviewModel(review: pending, report: report)
        #expect(!model.canApply)

        model.receive(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [ready],
            completedFlights: [],
            nextReassessmentAt: nil,
        ))
        #expect(model.canApply)
        #expect(model.saveState == .refreshed)

        model.receive(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [],
            completedFlights: [],
            nextReassessmentAt: nil,
        ))
        #expect(!model.canApply)
        #expect(model.review == nil)
        #expect(model.initialDay == pending.day)
    }
}
