import Foundation
import RegionKit
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct FlightReviewModelTests {
    @Test func anOpenDayFollowsGroupingWithoutChangingItsCorrectionAuthority() throws {
        let report = PreviewSupport.pairedFlightReport(matched: false, ready: true)
        let scan = try #require(report.dataIssueScan)
        let review = try #require(scan.reviews.first)
        let model = FlightReviewModel(review: review, report: report)
        let correction = try #require(review.pointCorrections.first)
        let phone = FlightAssessment.RecordingSource.device(PreviewSupport.secondFlightDevice)
        #expect(model.journeys.count == 2)
        #expect(model.journeys.first?.isPending == false)
        #expect(model.showsRecordingDevices)
        #expect(model.editedSources == [phone])
        let edit = try #require(model.editedPoints.first)
        let local = try #require(model.recordedPoints.first {
            $0.point.sample.timestamp == edit.sample.timestamp && $0.point.recordingSource != phone
        })
        #expect(model
            .deviceLabel(for: edit) == String(localized: .flightStatusDeviceNamed("Travel phone")))
        #expect(model
            .deviceLabel(for: local.point) == String(localized: .flightStatusDeviceCurrent))

        for matched in [true, false] {
            model.selectPointCorrection(correction)
            #expect(model.isConfirmingPointCorrection)
            let updated = Self.scan(review: review, matched: matched)
            report.setDataIssueScan(updated)
            model.receive(report.dataIssueScan)
            #expect(!model.isConfirmingPointCorrection)
            #expect(model.review == review)
            #expect(model.journeys.count == (matched ? 1 : 2))
            #expect(model.journeys.first?.members.count == (matched ? 2 : 1))
            #expect(model.canApply)
            #expect(model.editedSources == [phone])
        }
    }

    @Test func sameRevisionDismissalHidesTheSuggestionEvenOnFirstMount() throws {
        let report = PreviewSupport.pairedFlightReport(ready: true)
        let scan = try #require(report.dataIssueScan)
        let review = try #require(scan.reviews.first)
        let dismissed = try #require(review.dismissingProposal())
        let model = FlightReviewModel(review: review, report: report)
        model.receive(scan)
        let openedDuringDismissal = FlightReviewModel(
            review: dismissed,
            journeys: scan.journeys,
            report: report,
        )
        openedDuringDismissal.receive(scan)
        #expect(!openedDuringDismissal.canApply)

        model.receive(Self.scan(review: dismissed, matched: true, revision: scan.revision))
        model.receive(scan)
        #expect(!model.canApply)
        #expect(model.review == dismissed)
        #expect(model.journeys.first?.isPending == false)
        #expect(model.canEditPoints)
    }

    @Test(arguments: [false, true])
    func aFailedWritePicksUpTheNewSceneScanAndReportsTheError(point: Bool) async throws {
        let session = try await CorrectionSession()
        let write = TestStore.OperationGate()
        await session.store.gateNextSamplesRead(with: write)
        let task = session.startSave(point: point)
        await write.waitUntilReached()
        let updated = Self.scan(
            review: session.review,
            matched: session.model.journeys.count > 1,
        )
        // No view callback. The write completion must catch up with the scene.
        session.report.setDataIssueScan(updated)
        await session.store.failSamples()
        await write.release()
        await task.value
        #expect(session.model.saveState == .failed(SampleReadFailure().localizedDescription))
        #expect(Set(session.model.journeys) == Set(updated.journeys))
        #expect(session.model.pointConfirmation == nil)
        #expect(try await session.store.allSampleAttributionRevisions().isEmpty)
    }

    @Test(arguments: [false, true])
    func staleActionsStayBlockedAcrossRefreshFailureUntilANewScan(point: Bool) async throws {
        let session = try await CorrectionSession()
        let refresh = TestStore.OperationGate()
        let task = try await session.startStaleSave(point: point, refresh: refresh)
        let oldJourneys = session.model.journeys
        #expect(session.model.review == session.review)
        #expect(!session.model.canApply)
        #expect(!session.model.canEditPoints)
        await session.store.failSamples()
        await refresh.release()
        await task.value
        session.model.receive(session.report.dataIssueScan)
        #expect(session.model.refreshError == SampleReadFailure().localizedDescription)
        #expect(session.model.review == session.review)
        #expect(session.model.journeys == oldJourneys)
        #expect(!session.model.canApply)
        #expect(!session.model.canEditPoints)
        session.model.selectPointCorrection(session.correction)
        #expect(session.model.pointConfirmation == nil)

        let recovered = Self.scan(review: session.review, matched: oldJourneys.count > 1)
        session.report.setDataIssueScan(recovered)
        session.model.receive(session.report.dataIssueScan)
        #expect(session.model.journeys != oldJourneys)
        #expect(session.model.canApply)
        #expect(session.model.canEditPoints)
        #expect(session.model.saveState == .refreshed)
        #expect(try await session.store.allSampleAttributionRevisions().isEmpty)
    }

    @Test(arguments: [false, true], [false, true])
    func aReplacementScanControlsStaleActionsAndDismissal(
        point: Bool,
        replacementFinishesFirst: Bool,
    ) async throws {
        let session = try await CorrectionSession()
        try await session.report.services.journal.dismissIssue(id: session.review.id)
        let refresh = TestStore.OperationGate()
        let task = try await session.startStaleSave(point: point, refresh: refresh)
        let replacement = TestStore.OperationGate()
        await session.store.gateNextSamplesRead(with: replacement)
        let newer = Task { await session.report.rescanForIssues() }
        await replacement.waitUntilReached()
        if replacementFinishesFirst {
            await replacement.release()
            await newer.value
            await refresh.release()
            await task.value
        } else {
            await refresh.release()
            await task.value
            session.model.receive(session.report.dataIssueScan)
            #expect(session.model.review == session.review)
            #expect(!session.model.canApply)
            #expect(!session.model.canEditPoints)
            await replacement.release()
            await newer.value
            session.model.receive(session.report.dataIssueScan)
        }
        let accepted = try #require(session.report.dataIssueScan)
        let latest = try #require(accepted.reviews.first { $0.id == session.review.id })
        #expect(latest.proposal == nil)
        #expect(session.model.review == latest)
        #expect(Set(session.model.journeys) == Set(accepted.journeys(for: latest)))
        #expect(session.model.saveState == .refreshed)
        #expect(!session.model.canApply)
        #expect(session.model.canEditPoints)
        #expect(try await session.store.allSampleAttributionRevisions().isEmpty)
    }

    private static func scan(
        review: GPSCorrectionReview,
        matched: Bool,
        revision: UUID = UUID(),
    ) -> DataIssueScanResult {
        DataIssueScanResult(
            revision: revision,
            issues: review.proposal.map { [SampleCorrectionIssue(proposal: $0)] } ?? [],
            reviews: [review],
            completedFlights: review.flights.filter { !$0.isPending },
            journeys: matched ? [FlightJourney(members: review.flights)] : review.flights
                .map(FlightJourney.init),
            nextReassessmentAt: nil,
        )
    }

    @MainActor
    private struct CorrectionSession {
        let store: TestStore
        let report: YearReportModel
        let review: GPSCorrectionReview
        let model: FlightReviewModel
        let correction: FlightPointCorrection

        init() async throws {
            let store = try TestStore()
            let now = FlightReviewTestSupport.date(hour: 18)
            let report = YearReportModel(
                services: FlightReviewTestSupport.services(store: store, now: now),
                selectedYear: 2026,
                preferences: makePreferences(),
                now: { now },
            )
            try await FlightReviewTestSupport.seedMixedFlights(into: store)
            await report.refresh()
            await report.rescanForIssues()
            let review = try #require(report.correctionReviews.first { $0.proposal != nil })
            try #require(review.flights.count == 2)
            self.store = store
            self.report = report
            self.review = review
            model = FlightReviewModel(review: review, report: report)
            correction = try #require(review.pointCorrections.first)
        }

        func startSave(point: Bool) -> Task<Void, Never> {
            model.selectPointCorrection(correction)
            return Task {
                if point {
                    await model.applyPointCorrection(correction)
                } else {
                    await model.apply()
                }
            }
        }

        func startStaleSave(
            point: Bool,
            refresh: TestStore.OperationGate,
        ) async throws -> Task<Void, Never> {
            let late = LocationSample(
                timestamp: FlightReviewTestSupport.date(hour: 17.75),
                coordinate: FlightReviewTestSupport.destination,
                horizontalAccuracy: 20,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            )
            try await store.perform { try await store.add(sample: late) }
            let write = TestStore.OperationGate()
            await store.gateNextSamplesRead(with: write)
            let task = startSave(point: point)
            await write.waitUntilReached()
            await store.gateNextSamplesRead(with: refresh)
            await write.release()
            await refresh.waitUntilReached()
            return task
        }
    }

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
        await model.applyPointCorrection(include)
        #expect(model.saveState == .pointApplied)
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
            journeys: informational.flights.map(FlightJourney.init),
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

        await model.apply()

        #expect(model.saveState == .applied)
        #expect(!model.canApply)
        #expect(try await store.allSampleAttributionRevisions().count == proposal.edits.count)
        #expect(report.correctionReviews.allSatisfy { $0.proposal == nil })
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

        await model.apply()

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
            journeys: ready.flights.map(FlightJourney.init),
            nextReassessmentAt: nil,
        ))
        #expect(model.canApply)
        #expect(model.saveState == .refreshed)

        model.receive(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [],
            completedFlights: [],
            journeys: [],
            nextReassessmentAt: nil,
        ))
        #expect(!model.canApply)
        #expect(model.review == nil)
        #expect(model.initialDay == pending.day)
    }
}
