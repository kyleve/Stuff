import Foundation
import RegionKit
import Testing
@_spi(Testing) @testable import WhereCore

struct DataIssueScannerTests {
    @Test func priorYearMemberCanChangeAJourneyWithoutChangingTheVisibleReview() async throws {
        let store = try SwiftDataStore.inMemory()
        let route = FlightTrajectoryFixtures.self
        let clock = MutableClock(route.date(minutes: 2))
        let second = FlightTrajectoryFixtures.PairedFlight().secondDevice
        let samples = [
            route.sample(1, minutes: -10.25, east: 0),
            route.sample(2, minutes: -5.25, east: 75),
            route.sample(3, minutes: -0.25, east: 150),
            route.sample(4, minutes: 0.25, east: 157.5),
            route.sample(101, minutes: -10.25, east: 0, deviceID: second),
            route.sample(102, minutes: -5.25, east: 75, deviceID: second),
            route.sample(103, minutes: 0.25, east: 157.5, deviceID: second),
            route.sample(104, minutes: 1.25, east: 157.5, deviceID: second),
        ]
        try await store.perform {
            for sample in samples {
                try await store.add(sample: sample)
            }
        }
        let scanner = makeReviewScanner(store: store, now: { clock.now })
        func scan() async throws -> DataIssueScanResult {
            try await scanner.scan(
                year: 2026,
                primaryRegions: [],
                driftThresholdMeters: 1000,
                force: false,
            )
        }
        let initial = try await scan()
        #expect(initial.reviews.flatMap(\.flights).map(\.progress) == [.awaitingArrival])
        #expect(initial.journeys.map(\.progress) == [.flightLikely])
        #expect(initial.journeys.first?.members.count == 2)
        #expect(initial.nextReassessmentAt == route.date(minutes: 30.25))
        clock.advance(by: 28.25 * 60)
        let expired = try await scan()
        #expect(expired.reviews == initial.reviews)
        #expect(expired.journeys.map(\.progress) == [.awaitingArrival])
        #expect(expired.nextReassessmentAt == nil)
    }

    @Test func hiddenPriorYearCruiseStillExpiresProtectedEvidence() async throws {
        let store = try SwiftDataStore.inMemory()
        let clock = MutableClock(FlightTrajectoryFixtures.date(minutes: 1))
        // The callback just after midnight still supports cruise but is too
        // close to the last anchor to extend the observed travel interval.
        let samples = [
            FlightTrajectoryFixtures.sample(1, minutes: -10.25, east: 0),
            FlightTrajectoryFixtures.sample(2, minutes: -5.25, east: 75),
            FlightTrajectoryFixtures.sample(3, minutes: -0.25, east: 150),
            FlightTrajectoryFixtures.sample(4, minutes: 0.25, east: 157.5),
        ]
        try await store.perform {
            for sample in samples {
                try await store.add(sample: sample)
            }
        }
        let scanner = makeReviewScanner(store: store, now: { clock.now })
        let initial = try await scanner.scan(
            year: 2026,
            primaryRegions: [],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(initial.reviews.isEmpty)
        #expect(initial.journeys.isEmpty)
        #expect(initial.nextReassessmentAt == FlightTrajectoryFixtures.date(minutes: 30.25))
        clock.advance(by: 1800)
        let expired = try await scanner.scan(
            year: 2026,
            primaryRegions: [],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(expired.revision != initial.revision)
        #expect(expired.reviews.isEmpty)
        #expect(expired.nextReassessmentAt == nil)
    }

    @Test func hiddenPendingDaysStillSuppressWholeDayEdits() async throws {
        let harness = try SampleCorrectionTestSupport.makeHarness(
            now: FlightTrajectoryFixtures.date(minutes: 2900),
        )
        let samples = [
            FlightTrajectoryFixtures.sample(1, minutes: 0, east: 0),
            FlightTrajectoryFixtures.sample(2, minutes: 5, east: 75),
            FlightTrajectoryFixtures.sample(3, minutes: 10, east: 150),
            FlightTrajectoryFixtures.sample(
                4,
                minutes: 1450,
                east: 0,
                deviceID: SampleCorrectionTestSupport.editingDevice.id,
            ),
            FlightTrajectoryFixtures.sample(5, minutes: 2900, east: 150),
        ]
        try await harness.store.perform {
            for sample in samples {
                try await harness.store.add(sample: sample)
            }
        }
        let report = try await harness.reader.yearReport(for: 2026)
        let changes = AbruptLocationChangeDetector().detectIssues(
            in: DataIssueDetectorFixtures.input(days: report.days),
        )
        #expect(changes.count == 1)
        let scan = try await harness.services.resolution.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
            driftThresholdMeters: 1000,
            force: true,
        )
        #expect(scan.reviews.map(\.day.day) == [harness.day])
        #expect(scan.issues.isEmpty)
        let coordinator = harness.coordinator
        let travelDay = harness.day
        #expect(scan.completedFlights.isEmpty)
        for offset in [1, 2] {
            let review = try await coordinator.review(
                id: .flightDay(day: travelDay.adding(days: offset)),
                year: 2026,
                primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
                driftThresholdMeters: 1000,
            )
            #expect(review == nil)
        }
    }

    @Test func sparseFlightPublishesHistoryWithoutChangingPresenceOrOfferingAutomaticExclusions(
    ) async throws {
        let store = try SwiftDataStore.inMemory()
        let samples = FlightTrajectoryFixtures.sparseFlight()
        let now = FlightTrajectoryFixtures.date(minutes: 285)
        try await store.perform {
            for sample in samples {
                try await store.add(sample: sample)
            }
        }
        let scanner = makeReviewScanner(store: store, now: { now })
        let scan = try await scanner.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
            driftThresholdMeters: 1000,
            force: true,
        )
        #expect(scan.completedFlights.count == 1)
        #expect(scan.issues.isEmpty)
        let review = try #require(scan.reviews.first)
        #expect(review.proposal == nil)
        #expect(review.flights == scan.completedFlights)
        #expect(Set(review.points.map(\.sample.id)) == Set(samples.map(\.id)))
        #expect(scan.completedFlights[0].completedDays(in: SampleCorrectionTestSupport.calendar)
            == [CalendarDay(from: now, in: SampleCorrectionTestSupport.calendar)])
        #expect(try await Set(store.allSamples()) == Set(samples))
    }

    private static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return cal
    }

    private static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.startOfDay(for: calendar.date(from: DateComponents(
            year: year,
            month: month,
            day: day,
        ))!)
    }

    private static func time(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func makeServices(now: @escaping @Sendable () -> Date) throws -> WhereServices {
        let store = try SwiftDataStore.inMemory()
        return WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            aggregator: DayAggregator(calendar: Self.calendar, timeZone: Self.calendar.timeZone),
            now: now,
        )
    }

    private func makeScanner(
        store: SwiftDataStore,
        now: @escaping @Sendable () -> Date,
        scanInterval: TimeInterval = 3600,
    ) -> DataIssueScanner {
        let reader = ReportReader(
            store: store,
            aggregator: DayAggregator(calendar: Self.calendar, timeZone: Self.calendar.timeZone),
            attributor: RegionAttributor.shared,
        )
        return DataIssueScanner(
            reportReader: reader,
            attributor: RegionAttributor.shared,
            calendar: Self.calendar,
            now: now,
            scanInterval: scanInterval,
        )
    }

    private func makeReviewScanner(
        store: SwiftDataStore,
        now: @escaping @Sendable () -> Date,
        attributor: any RegionAttributing = SampleCorrectionTestSupport.attribution,
        detectors: [any DataIssueDetecting] = [],
        storeChanges: AsyncStream<Void> = AsyncStream { $0.finish() },
    ) -> DataIssueScanner {
        DataIssueScanner(
            reportReader: ReportReader(
                store: store,
                aggregator: SampleCorrectionTestSupport.aggregator,
                attributor: attributor,
            ),
            attributor: attributor,
            calendar: SampleCorrectionTestSupport.calendar,
            now: now,
            scanInterval: 3 * 60 * 60,
            detectors: detectors,
            storeChanges: storeChanges,
        )
    }

    @Test func matchedArrivalPreservesIndependentReviewsEditsAndRemovalCutoffs() async throws {
        let pair = FlightTrajectoryFixtures.PairedFlight()
        let harness = try SampleCorrectionTestSupport.makeHarness(now: pair.now)
        let store = harness.store
        let samples = pair.pending + pair.confirmed
        // An exclusion changes effective attribution. The raw departure fix
        // still belongs to the pending recording and can support a match.
        let exclusion = SampleAttributionRevision(
            id: .init(rawValue: UUID()),
            sampleID: FlightTrajectoryFixtures.sampleID(1),
            updatedAt: pair.now,
            changedByDeviceID: pair.secondDevice,
            replacementRegions: [],
        )
        try await store.perform {
            for sample in samples {
                try await store.add(sample: sample)
            }
            try await store.addSampleAttributionRevision(exclusion)
        }
        let attribution = SampleCorrectionTestSupport.attribution
        let baseline = try await SampleCorrectionAssessment(
            attributor: attribution,
            calendar: SampleCorrectionTestSupport.calendar,
        ).assess(
            reads: harness.reader.dataIssueReads(for: 2026),
            primaryRegions: attribution.loadedRegions,
            driftThresholdMeters: 1000,
            now: pair.now,
        )
        let scanner = makeReviewScanner(store: store, now: { pair.now })
        func scan() async throws -> DataIssueScanResult {
            try await scanner.scan(
                year: 2026,
                primaryRegions: attribution.loadedRegions,
                driftThresholdMeters: 1000,
                force: true,
            )
        }
        let matched = try await scan()
        let review = try #require(matched.reviews.first)
        #expect(matched.journeys.map(\.members.count) == [2])
        #expect(matched.journeys(for: review) == matched.journeys)
        #expect(matched.journeys.first?.members == baseline.flights)
        #expect(matched.journeys.first?.progress.arrival?.confirmedAt == pair.now)
        #expect(matched.reviews == baseline.reviews)
        #expect(matched.nextReassessmentAt == baseline.nextReassessmentAt)
        #expect(matched.nextReassessmentAt == FlightTrajectoryFixtures.date(minutes: 70))
        #expect(matched.issues.map(\.id) == [review.id])
        #expect(review.proposal?.edits.map(\.sampleID) == [FlightTrajectoryFixtures.sampleID(102)])
        #expect(Set(review.pointCorrections.map(\.sampleID)) ==
            Set(pair.confirmed.prefix(3).map(\.id)))

        try await store.perform {
            try await store.setIssueDismissed(true, id: review.id, by: pair.secondDevice)
        }
        let dismissed = try await scan()
        #expect(dismissed.issues.isEmpty)
        let informational = try #require(review.dismissingProposal())
        #expect(dismissed.reviews == [informational])
        #expect(dismissed.journeys == matched.journeys)
        #expect(dismissed.completedFlights == matched.completedFlights)

        try await store.perform {
            try await store.addRecordingDeviceRemoval(.init(
                id: .init(rawValue: UUID()),
                deviceID: pair.secondDevice,
                removedAt: FlightTrajectoryFixtures.date(minutes: 40),
                removedByDeviceID: FlightTrajectoryFixtures.device,
            ))
        }
        let removed = try await scan()
        #expect(removed.journeys.map(\.progress) == [.flightLikely])
        #expect(removed.completedFlights.isEmpty)
        #expect(try await Set(store.allSamples()) == Set(samples))
        #expect(try await store.allSampleAttributionRevisions() == [exclusion])
    }

    @Test func localFixesRebuildJourneysWithoutChangingReportTotals() async throws {
        let pair = FlightTrajectoryFixtures.PairedFlight()
        let harness = try SampleCorrectionTestSupport.makeHarness(now: pair.now)
        let store = harness.store
        func add(_ samples: [LocationSample]) async throws {
            try await store.perform {
                for sample in samples {
                    try await store.add(sample: sample)
                }
            }
        }
        try await add(pair.pending)
        let scanner = makeReviewScanner(
            store: store,
            now: { pair.now },
            storeChanges: store.changes(),
        )
        @Sendable func scan(
            _ scanner: DataIssueScanner,
            force: Bool = false,
        ) async throws -> DataIssueScanResult {
            try await scanner.scan(
                year: 2026,
                primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
                driftThresholdMeters: 1000,
                force: force,
            )
        }
        let before = try await harness.reader.yearReport(for: 2026)
        let local = try await scan(scanner)
        #expect(local.journeys.map(\.progress) == [.flightLikely])
        try await add(pair.confirmed)
        try await waitUntil { try await scan(scanner).journeys.first?.members.count == 2 }
        let joined = try await scan(scanner)
        #expect(joined.revision != local.revision)
        #expect(joined.journeys.first?.progress.arrival?.confirmedAt == pair.now)
        let cached = try await scan(scanner)
        #expect(cached.revision == joined.revision)
        let forced = try await scan(scanner, force: true)
        #expect(forced.revision != joined.revision)
        #expect(forced.journeys == joined.journeys)

        try await add(pair.conflictingFixes)
        try await waitUntil { try await scan(scanner).journeys.count == 2 }
        let split = try await scan(scanner)
        #expect(split.revision != forced.revision)
        #expect(split.journeys.map(\.isPending) == [true, false])
        let rebuilt = try await scan(makeReviewScanner(store: store, now: { pair.now }))
        #expect(rebuilt.revision != split.revision)
        #expect(rebuilt.journeys == split.journeys)
        let after = try await harness.reader.yearReport(for: 2026)
        #expect(after.days == before.days)
        #expect(after.totals == before.totals)
    }

    @Test(arguments: [false, true])
    func dismissalRemovesReadyReviewWithItsIssue(isFlight: Bool) async throws {
        let store = try SwiftDataStore.inMemory()
        let samples = isFlight ? FlightTrajectoryFixtures.turningFlight().samples : [
            SampleCorrectionAssessmentFixtures.point(101, minutes: 0, longitude: -0.001),
            SampleCorrectionAssessmentFixtures.point(102, minutes: 5, longitude: 0.0005),
            SampleCorrectionAssessmentFixtures.point(103, minutes: 10, longitude: -0.001),
        ]
        try await store.perform {
            for sample in samples {
                try await store.add(sample: sample)
            }
        }
        let attributor: any RegionAttributing = isFlight
            ? SampleCorrectionTestSupport.attribution : SampleCorrectionAssessmentFixtures
            .Boundary()
        let scanner = makeReviewScanner(
            store: store,
            now: { FlightTrajectoryFixtures.date(minutes: 150) },
            attributor: attributor,
        )
        let initial = try await scanner.scan(
            year: 2026,
            primaryRegions: attributor.loadedRegions,
            driftThresholdMeters: 1000,
            force: true,
        )
        let issue = try #require(initial.issues.first)
        try #require(initial.reviews.first?.proposal != nil)
        try await store.perform { try await store.setIssueDismissed(
            true,
            id: issue.id,
            by: CurrentRecordingDevice.preview.id,
        ) }
        let dismissed = try await scanner.scan(
            year: 2026,
            primaryRegions: attributor.loadedRegions,
            driftThresholdMeters: 1000,
            force: true,
        )
        #expect(dismissed.issues.isEmpty)
        #expect(dismissed.completedFlights == initial.completedFlights)
        #expect(dismissed.completedFlights.isEmpty == !isFlight)
        #expect(dismissed.reviews.isEmpty)
        #expect(dismissed.nextReassessmentAt == nil)
    }

    @Test(arguments: [false, true])
    func dismissalRetainsInformationalFlightReviews(isCompleted: Bool) async throws {
        let store = try SwiftDataStore.inMemory()
        let trace = FlightTrajectoryFixtures.turningFlight()
        let now = isCompleted ? trace.readyAt : trace.lastCruiseAt
        let day = CalendarDay(from: now, in: SampleCorrectionTestSupport.calendar)
        let reviewID = DataIssueID.flightDay(day: day)
        try await store.perform {
            for sample in trace.samples where sample.timestamp <= now {
                try await store.add(sample: sample)
            }
            if isCompleted {
                try await store.setManualDay(DayPresence(
                    day: day,
                    regions: [.california],
                    isAuthoritative: true,
                    changedByDeviceID: CurrentRecordingDevice.preview.id,
                ))
            }
            try await store.setIssueDismissed(
                true,
                id: reviewID,
                by: CurrentRecordingDevice.preview.id,
            )
        }
        let scanner = makeReviewScanner(store: store, now: { now })
        let scan = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: true,
        )
        #expect(scan.issues.isEmpty)
        let review = try #require(scan.reviews.first)
        #expect(review.id == reviewID)
        #expect(review.proposal == nil)
        #expect(review.isPending == !isCompleted)
        #expect(scan.nextReassessmentAt == review.flight?.reassessment.scheduledDate)
    }

    @Test(arguments: [false, true])
    func dismissingCompletedFlightKeepsSameDayPendingReview(pendingFirst: Bool) async throws {
        let trace = FlightTrajectoryFixtures.mixedFlights(
            pendingFirst: pendingFirst,
            separateDevices: false,
        )
        let store = try SwiftDataStore.inMemory()
        try await store.perform {
            for sample in trace.samples {
                try await store.add(sample: sample)
            }
        }
        let scanner = makeReviewScanner(store: store, now: { trace.readyAt })
        let initial = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: true,
        )
        try #require(initial.issues.count == 1)
        let review = try #require(initial.reviews.first)
        try #require(review.proposal != nil)
        try await store.perform { try await store.setIssueDismissed(
            true,
            id: review.id,
            by: CurrentRecordingDevice.preview.id,
        ) }

        let dismissed = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: true,
        )

        #expect(dismissed.issues.isEmpty)
        let informational = try #require(review.dismissingProposal())
        #expect(dismissed.reviews == [informational])
        #expect(try await store.allSampleAttributionRevisions().isEmpty)
    }

    @Test func scanPublishesPendingReviewsWithoutActionableGPSIssues() async throws {
        let store = try SwiftDataStore.inMemory()
        let now = FlightTrajectoryFixtures.date(minutes: 25)
        let samples = FlightTrajectoryFixtures.turningFlight().samples
            .filter { $0.timestamp <= now }
        try await store.perform {
            for sample in samples {
                try await store.add(sample: sample)
            }
        }
        let scanner = makeReviewScanner(store: store, now: { now })
        let first = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        let review = try #require(first.reviews.first)
        #expect(review.isPending)
        #expect(review.proposal == nil)
        #expect(review.flight?.progress == .flightLikely)
        #expect(first.issues.isEmpty)
        #expect(try await scanner.currentIssueCount(year: 2026, driftThresholdMeters: 1000) == 0)
        let repeated = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        // The issue count's independently ranked primary set can change the key;
        // the next call with this same key must publish one coherent result.
        let cached = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(cached.revision == repeated.revision)
        #expect(cached.reviews == repeated.reviews)
        #expect(cached.issues.map(\.id) == repeated.issues.map(\.id))
    }

    @Test func appliedCorrectionsPreserveHistoricalFlightIndicators() async throws {
        let harness = try await SampleCorrectionTestSupport.completedFlight()
        let scanner = makeReviewScanner(
            store: harness.store,
            now: { FlightTrajectoryFixtures.date(minutes: 150) },
        )
        let before = try await scanner.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution
                .loadedRegions,
            driftThresholdMeters: 1000,
            force: true,
        )
        let proposal = try #require(before.reviews.first?.proposal)
        guard case .applied = try await harness.coordinator.apply(proposal) else {
            Issue.record("The unchanged flight correction must apply")
            return
        }
        let after = try await scanner.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution
                .loadedRegions,
            driftThresholdMeters: 1000,
            force: true,
        )
        #expect(before.completedFlights.count == 1)
        #expect(after.completedFlights == before.completedFlights)
    }

    @Test(arguments: [false, true])
    func repeatedScansPreserveOneReadyReviewAndIssue(force: Bool) async throws {
        let harness = try await SampleCorrectionTestSupport.completedFlight()
        let scanner = makeReviewScanner(
            store: harness.store,
            now: { FlightTrajectoryFixtures.date(minutes: 150) },
        )
        let first = try await scanner.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
            driftThresholdMeters: 1000,
            force: false,
        )
        let proposal = try #require(first.reviews.first?.proposal)
        try #require(!proposal.edits.isEmpty)
        #expect(first.issues.map(\.id) == [proposal.reviewID])
        #expect(first.reviews.map(\.id) == [proposal.reviewID])

        let repeated = try await scanner.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
            driftThresholdMeters: 1000,
            force: force,
        )
        #expect((repeated.revision == first.revision) == !force)
        #expect(repeated.issues.map(\.id) == first.issues.map(\.id))
        #expect(repeated.reviews == first.reviews)
        #expect(repeated.nextReassessmentAt == first.nextReassessmentAt)
        #expect(try await harness.store.allSampleAttributionRevisions().isEmpty)
        #expect(try await Set(harness.store.allSamples())
            == Set(FlightTrajectoryFixtures.turningFlight().samples))
    }

    @Test(.timeLimit(.minutes(1)))
    func overlappingColdScansReplaceTheCacheWithoutAccumulatingResults() async throws {
        let harness = try await SampleCorrectionTestSupport.completedFlight()
        let (writerStarted, writerStartedContinuation) = AsyncStream.makeStream(of: Void.self)
        let (release, releaseContinuation) = AsyncStream.makeStream(of: Void.self)
        let (scanStarted, scanStartedContinuation) = AsyncStream.makeStream(of: Void.self)
        defer {
            releaseContinuation.yield()
            releaseContinuation.finish()
            writerStartedContinuation.finish()
            scanStartedContinuation.finish()
        }
        let scanner = makeReviewScanner(store: harness.store, now: {
            scanStartedContinuation.yield()
            return FlightTrajectoryFixtures.date(minutes: 150)
        })
        async let writer: Void = harness.store.perform {
            writerStartedContinuation.yield()
            writerStartedContinuation.finish()
            for await _ in release {
                break
            }
        }
        for await _ in writerStarted {
            break
        }
        // Both scans capture an empty cache before their reads can pass the
        // exclusive writer. Releasing it makes both independent misses finish.
        async let first = scanner.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
            driftThresholdMeters: 1000,
            force: false,
        )
        async let second = scanner.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
            driftThresholdMeters: 1000,
            force: false,
        )
        var startedScans = 0
        for await _ in scanStarted {
            startedScans += 1
            if startedScans == 2 {
                break
            }
        }
        releaseContinuation.yield()
        releaseContinuation.finish()
        try await writer
        let firstResult = try await first
        let secondResult = try await second
        let proposal = try #require(firstResult.reviews.first?.proposal)
        try #require(!proposal.edits.isEmpty)
        for result in [firstResult, secondResult] {
            #expect(result.issues.map(\.id) == [proposal.reviewID])
            #expect(result.reviews.map(\.id) == [proposal.reviewID])
            #expect(result.reviews == firstResult.reviews)
            #expect(result.nextReassessmentAt == firstResult.nextReassessmentAt)
        }
        let cached = try await scanner.scan(
            year: 2026,
            primaryRegions: SampleCorrectionTestSupport.attribution.loadedRegions,
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect([firstResult.revision, secondResult.revision].contains(cached.revision))
        #expect(cached.issues.map(\.id) == [proposal.reviewID])
        #expect(cached.reviews == firstResult.reviews)
        #expect(try await harness.store.allSampleAttributionRevisions().isEmpty)
    }

    @Test func flightFreshnessDeadlineExpiresTheCacheBeforeTheScanInterval() async throws {
        let store = try SwiftDataStore.inMemory()
        let clock = MutableClock(FlightTrajectoryFixtures.date(minutes: 25))
        let samples = FlightTrajectoryFixtures.turningFlight().samples
            .filter { $0.timestamp <= clock.now }
        try await store.perform {
            for sample in samples {
                try await store.add(sample: sample)
            }
        }
        let scanner = makeReviewScanner(store: store, now: { clock.now })
        let first = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(first.nextReassessmentAt == FlightTrajectoryFixtures.date(minutes: 55))
        clock.advance(by: 1799)
        let beforeDeadline = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(beforeDeadline.revision == first.revision)
        clock.advance(by: 1)
        let expired = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(expired.revision != first.revision)
        let review = try #require(expired.reviews.first)
        #expect(review.flight?.progress == .awaitingArrival)
        #expect(review.isPending)
        #expect(review.proposal == nil)
        #expect(expired.issues.isEmpty)
    }

    @Test func midnightFlightReviewsOwnTheirTransitionBeforeAndAfterArrival() async throws {
        let store = try SwiftDataStore.inMemory()
        let unrelatedEarlier = CalendarDay(year: 2026, month: 1, day: 1)
        let unrelatedLater = CalendarDay(year: 2026, month: 1, day: 2)
        let departureDay = CalendarDay(year: 2026, month: 1, day: 4)
        let arrivalDay = CalendarDay(year: 2026, month: 1, day: 5)
        let unrelatedID = DataIssueID.abruptChange(earlier: unrelatedEarlier, later: unrelatedLater)
        let flightTransitionID = DataIssueID.abruptChange(earlier: departureDay, later: arrivalDay)
        let clock = MutableClock(FlightTrajectoryFixtures.date(minutes: 5768))
        // Grounded in California just before midnight, then sustained flight
        // over Other after midnight. The resulting day sets are disjoint.
        let samples = [
            FlightTrajectoryFixtures.sample(1, minutes: 5750, east: 0),
            FlightTrajectoryFixtures.sample(2, minutes: 5755, east: 0),
            FlightTrajectoryFixtures.sample(3, minutes: 5758, east: 0),
            FlightTrajectoryFixtures.sample(4, minutes: 5763, east: 75),
            FlightTrajectoryFixtures.sample(5, minutes: 5768, east: 150),
        ]
        try await store.perform {
            try await store.setManualDay(DayPresence(
                day: unrelatedEarlier,
                regions: [.newYork],
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
            try await store.setManualDay(DayPresence(
                day: unrelatedLater,
                regions: [.ontario],
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
            for sample in samples {
                try await store.add(sample: sample)
            }
        }
        let reader = ReportReader(
            store: store,
            aggregator: SampleCorrectionTestSupport.aggregator,
            attributor: SampleCorrectionTestSupport.attribution,
        )
        let report = try await reader.yearReport(for: 2026)
        let abruptChanges = AbruptLocationChangeDetector().detectIssues(
            in: DataIssueDetectorFixtures.input(days: report.days),
        )
        #expect(Set(abruptChanges.map(\.id)) == [unrelatedID, flightTransitionID])
        let scanner = makeReviewScanner(
            store: store,
            now: { clock.now },
            detectors: [AbruptLocationChangeDetector()],
        )
        let pending = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(Set(pending.reviews.map(\.day.day)) == [departureDay, arrivalDay])
        let allPending = pending.reviews.allSatisfy(\.isPending)
        #expect(allPending)
        #expect(pending.reviews.allSatisfy { $0.flight?.progress == .flightLikely })
        #expect(pending.issues.map(\.id) == [unrelatedID])

        clock.advance(by: 30 * 60)
        let stale = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        let allStillPending = stale.reviews.allSatisfy(\.isPending)
        #expect(allStillPending)
        #expect(stale.reviews.allSatisfy { $0.flight?.progress == .awaitingArrival })
        #expect(stale.issues.map(\.id) == [unrelatedID])

        // Late callbacks establish a real ten-minute ground dwell. Arrival
        // exposes the precise GPS edit without reviving a whole-day rewrite.
        try await store.perform {
            try await store.add(sample: FlightTrajectoryFixtures.sample(
                6,
                minutes: 5773,
                east: 150,
            ))
            try await store.add(sample: FlightTrajectoryFixtures.sample(
                7,
                minutes: 5778,
                east: 150,
            ))
        }
        await scanner.invalidate()
        let completed = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        let hasPendingReview = completed.reviews.contains(where: \.isPending)
        #expect(!hasPendingReview)
        #expect(completed.reviews.allSatisfy {
            $0.flight?
                .progress == .completed(arrival: .observedGround(
                    firstObservedAt: FlightTrajectoryFixtures.date(minutes: 5768),
                    confirmedAt: FlightTrajectoryFixtures.date(minutes: 5778),
                ))
        })
        #expect(Set(completed.issues.map(\.id)) == [unrelatedID, .flightDay(day: arrivalDay)])
        let proposal = try #require(completed.reviews.first { $0.day.day == arrivalDay }?.proposal)
        #expect(proposal.edits.map(\.sampleID) == [FlightTrajectoryFixtures.sampleID(4)])
    }

    @Test func driftOnlyReviewDoesNotSuppressAnAbruptTransition() async throws {
        let store = try SwiftDataStore.inMemory()
        let earlier = CalendarDay(year: 2026, month: 1, day: 1)
        let later = CalendarDay(year: 2026, month: 1, day: 2)
        let samples = [
            SampleCorrectionAssessmentFixtures.point(1, minutes: 1440, longitude: -0.001),
            SampleCorrectionAssessmentFixtures.point(2, minutes: 1445, longitude: 0.001),
            SampleCorrectionAssessmentFixtures.point(3, minutes: 1450, longitude: -0.001),
        ]
        try await store.perform {
            try await store.setManualDay(DayPresence(
                day: earlier,
                regions: [.newYork],
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
            for sample in samples {
                try await store.add(sample: sample)
            }
        }
        let scanner = makeReviewScanner(
            store: store,
            now: { FlightTrajectoryFixtures.date(minutes: 1460) },
            attributor: SampleCorrectionAssessmentFixtures.Boundary(),
            detectors: [AbruptLocationChangeDetector()],
        )
        let result = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        let review = try #require(result.reviews.first)
        #expect(review.flights.isEmpty)
        #expect(review.proposal != nil)
        #expect(Set(result.issues.map(\.id)) == [
            .abruptChange(earlier: earlier, later: later),
            .borderDrift(day: later),
        ])
    }

    @Test func primaryRegionChangesInvalidateTheCoherentResultKey() async throws {
        let store = try SwiftDataStore.inMemory()
        let now = FlightTrajectoryFixtures.date(minutes: 25)
        let scanner = makeReviewScanner(store: store, now: { now })
        let first = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 1000,
            force: false,
        )
        let changed = try await scanner.scan(
            year: 2026,
            primaryRegions: [.newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(changed.revision != first.revision)
        let repeated = try await scanner.scan(
            year: 2026,
            primaryRegions: [.newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(repeated.revision == changed.revision)
    }

    @Test func aRawFixRefreshesReviewsWhenTheAggregateReportIsUnchanged() async throws {
        let store = try SwiftDataStore.inMemory()
        let now = FlightTrajectoryFixtures.date(minutes: 30)
        let trace = FlightTrajectoryFixtures.turningFlight()
        let initialSamples = trace.samples.filter {
            $0.timestamp <= FlightTrajectoryFixtures.date(minutes: 25)
        }
        try await store.perform {
            for sample in initialSamples {
                try await store.add(sample: sample)
            }
        }
        let scanner = makeReviewScanner(store: store, now: { now }, storeChanges: store.changes())
        let reader = ReportReader(
            store: store,
            aggregator: SampleCorrectionTestSupport.aggregator,
            attributor: SampleCorrectionTestSupport.attribution,
        )
        let beforeReport = try await reader.yearReport(for: 2026)
        let first = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        let denseFix = try #require(trace.samples.first { $0.id == trace.shortIntervalID })
        try await store.perform { try await store.add(sample: denseFix) }
        let afterReport = try await reader.yearReport(for: 2026)
        #expect(beforeReport.days == afterReport.days)
        #expect(beforeReport.totals == afterReport.totals)
        try await waitUntil {
            let scan = try await scanner.scan(
                year: 2026,
                primaryRegions: [.california, .newYork],
                driftThresholdMeters: 1000,
                force: false,
            )
            return scan.revision != first.revision
        }
        let refreshed = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(refreshed.revision != first.revision)
        #expect(refreshed.reviews.first?.flight?.lastObservationAt == denseFix.timestamp)
        #expect(refreshed.reviews.first?.flight?.lastObservationAt
            != first.reviews.first?.flight?.lastObservationAt)
    }

    @Test(.timeLimit(.minutes(1)))
    func invalidationDuringASuspendedReadCannotRepublishTheOldScan() async throws {
        let store = try SwiftDataStore.inMemory()
        let clock = MutableClock(FlightTrajectoryFixtures.date(minutes: 40))
        let pair = FlightTrajectoryFixtures.PairedFlight()
        let initial = pair.pending + pair.confirmed.dropLast(2)
        try await store.perform {
            for sample in initial {
                try await store.add(sample: sample)
            }
        }
        let next = FlightTrajectoryFixtures.sample(4, minutes: 40.5, east: 607.5, north: 5)
        let opposite = FlightTrajectoryFixtures.sample(
            106,
            minutes: 40.5,
            east: 607.5,
            north: -5,
            deviceID: pair.secondDevice,
        )
        let before = try await makeReviewScanner(store: store, now: { clock.now }).scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        try #require(before.journeys.map(\.members.count) == [2])
        let (writerStarted, writerStartedContinuation) = AsyncStream.makeStream(of: Void.self)
        let (release, releaseContinuation) = AsyncStream.makeStream(of: Void.self)
        let (scanStarted, scanStartedContinuation) = AsyncStream.makeStream(of: Void.self)
        defer {
            releaseContinuation.yield()
            releaseContinuation.finish()
            writerStartedContinuation.finish()
            scanStartedContinuation.finish()
        }
        let scanner = makeReviewScanner(store: store, now: {
            let captured = clock.now
            scanStartedContinuation.yield()
            return captured
        })
        let writer = Task {
            try await store.perform {
                try await store.add(sample: next)
                try await store.add(sample: opposite)
                writerStartedContinuation.yield()
                writerStartedContinuation.finish()
                for await _ in release {
                    break
                }
            }
        }
        for await _ in writerStarted {
            break
        }
        let scan = Task {
            try await scanner.scan(
                year: 2026,
                primaryRegions: [.california, .newYork],
                driftThresholdMeters: 1000,
                force: false,
            )
        }
        for await _ in scanStarted {
            break
        }
        // The suspended attempt captured 00:40. At that time the two later
        // fixes are still in the future and the recordings would match.
        clock.advance(by: 30)
        await scanner.invalidate()
        releaseContinuation.yield()
        releaseContinuation.finish()
        try await writer.value
        let result = try await scan.value
        let review = try #require(result.reviews.first)
        #expect(review.isPending)
        #expect(review.flight?.lastObservationAt == next.timestamp)
        #expect(review.flight?.progress == .flightLikely)
        #expect(result.journeys.map(\.members.count) == [1, 1])
        let cached = try await scanner.scan(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 1000,
            force: false,
        )
        #expect(cached.revision == result.revision)
        #expect(cached.reviews == result.reviews)
        #expect(cached.journeys == result.journeys)
    }

    /// The speed-based `FlightDayDetector` must ignore manual and
    /// evidence-implied samples: their timestamps are user-asserted, so a speed
    /// computed across them is meaningless. The exact coast-to-coast pattern
    /// that flags as GPS produces no flight issue when recorded as manual /
    /// evidence fixes (the scanner's `gpsSamplesByDay` filters them out).
    @Test func flightDetectionIgnoresManualAndEvidenceSamples() async throws {
        let store = try SwiftDataStore.inMemory()
        let fixedNow = Self.day(2026, 6, 15)
        let scanner = makeScanner(store: store, now: { fixedNow })

        let jfk = Coordinate(latitude: 40.6413, longitude: -73.7781)
        let sfo = Coordinate(latitude: 37.6213, longitude: -122.3790)
        let illinois = Coordinate(latitude: 40.29, longitude: -90.39)
        let colorado = Coordinate(latitude: 39.53, longitude: -106.16)
        let nevada = Coordinate(latitude: 38.68, longitude: -116.90)
        let evidence = SampleSource.evidenceImplied(id: UUID(), kind: .other(nil))
        let fixes: [(Int, Coordinate, SampleSource)] = [
            (8, jfk, .manual),
            (9, jfk, .manual),
            (12, jfk, .manual),
            (13, illinois, .manual),
            (14, colorado, .manual),
            (15, nevada, evidence),
            (17, sfo, .manual),
            (18, sfo, .manual),
        ]
        try await store.perform {
            for (hour, coordinate, source) in fixes {
                try await store.add(sample: LocationSample(
                    timestamp: Self.time(2026, 3, 15, hour),
                    coordinate: coordinate,
                    horizontalAccuracy: 20,
                    source: source,
                    recordingDeviceID: source.isGPS ? CurrentRecordingDevice.preview.id : nil,
                    assertedByDeviceID: source.isGPS ? nil : CurrentRecordingDevice.preview.id,
                ))
            }
        }

        let issues = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 10000,
            force: true,
        )
        #expect(!issues.contains { $0.category == .flightDay })
    }

    @Test func issues_returnsSortedIssues() async throws {
        let fixedNow = Self.day(2026, 6, 15)
        let services = try makeServices(now: { fixedNow })
        let scanner = services.resolution

        let issues = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california, .newYork],
            driftThresholdMeters: 10000,
            force: true,
        )
        #expect(!issues.isEmpty)
        #expect(issues.allSatisfy { $0.category == .missingDays })
    }

    @Test func issues_excludesDismissedKeys() async throws {
        let fixedNow = Self.day(2026, 6, 15)
        let services = try makeServices(now: { fixedNow })
        let scanner = services.resolution

        let first = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
            force: true,
        )
        guard let issue = first.first else {
            Issue.record("Expected at least one issue")
            return
        }

        try await services.journal.dismissIssue(id: issue.id)

        let second = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
            force: true,
        )
        #expect(second.allSatisfy { $0.id != issue.id })
    }

    /// Within the interval, a non-forced call serves the cached result even
    /// after the underlying dismissed set changes; once the interval elapses it
    /// recomputes and reflects the change. Dismissing one of the returned keys
    /// out from under the cache is the observable lever: a served cache still
    /// contains it, a recompute drops it.
    @Test func issues_throttleServesCacheUntilIntervalElapses() async throws {
        let clock = MutableClock(Self.day(2026, 6, 15))
        let store = try SwiftDataStore.inMemory()
        let scanner = makeScanner(store: store, now: { clock.now })

        let first = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        let dismissedID = try #require(first.first).id
        try await store.perform { try await store.setIssueDismissed(
            true,
            id: dismissedID,
            by: CurrentRecordingDevice.preview.id,
        ) }

        // Within the interval: the cache is served, so the new dismissal is not
        // yet reflected.
        clock.advance(by: 30 * 60)
        let cached = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        #expect(cached.map(\.id) == first.map(\.id))
        #expect(cached.contains { $0.id == dismissedID })

        // Past the interval: recomputes and drops the dismissed issue.
        clock.advance(by: 4 * 60 * 60)
        let recomputed = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        #expect(!recomputed.contains { $0.id == dismissedID })
    }

    @Test func issues_forceRecomputesWithinInterval() async throws {
        let now = Self.day(2026, 6, 15)
        let store = try SwiftDataStore.inMemory()
        let scanner = makeScanner(store: store, now: { now })

        let first = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        let dismissedID = try #require(first.first).id
        try await store.perform { try await store.setIssueDismissed(
            true,
            id: dismissedID,
            by: CurrentRecordingDevice.preview.id,
        ) }

        // `force` ignores the throttle and reflects the dismissal immediately,
        // without advancing `now`.
        let forced = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
            force: true,
        )
        #expect(!forced.contains { $0.id == dismissedID })
    }

    @Test func issues_recomputesWhenThresholdChanges() async throws {
        let now = Self.day(2026, 6, 15)
        let store = try SwiftDataStore.inMemory()
        let scanner = makeScanner(store: store, now: { now })

        let first = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        let dismissedID = try #require(first.first).id
        try await store.perform { try await store.setIssueDismissed(
            true,
            id: dismissedID,
            by: CurrentRecordingDevice.preview.id,
        ) }

        // A different threshold is a cache-key miss, so it recomputes even
        // within the interval and without `force`.
        let differentThreshold = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 25000,
        )
        #expect(!differentThreshold.contains { $0.id == dismissedID })
    }

    /// A calendar-day rollover is a cache-key miss, so the scan recomputes even
    /// within `scanInterval` and without `force` — the missing-days backlog
    /// cutoff is day-relative, so a day that crosses it mid-throttle must show up
    /// without anyone tracking the rollover. Dismissing a returned key is the
    /// observable lever: a served cache still contains it, a recompute drops it.
    @Test func issues_recomputesWhenCalendarDayRollsOver() async throws {
        // 23:30 local, so a sub-`scanInterval` advance still crosses midnight.
        let clock = MutableClock(Self.day(2026, 6, 15).addingTimeInterval(23.5 * 60 * 60))
        let store = try SwiftDataStore.inMemory()
        let scanner = makeScanner(store: store, now: { clock.now })

        let first = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        let dismissedID = try #require(first.first).id
        try await store.perform { try await store.setIssueDismissed(
            true,
            id: dismissedID,
            by: CurrentRecordingDevice.preview.id,
        ) }

        // 40 min later it is the next calendar day but still well inside the 1h
        // throttle, so only the day-key miss can drive the recompute that drops
        // the now-dismissed key.
        clock.advance(by: 40 * 60)
        let nextDay = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        #expect(!nextDay.contains { $0.id == dismissedID })
    }

    @Test func issues_recomputesWhenYearChanges() async throws {
        let now = Self.day(2026, 6, 15)
        let store = try SwiftDataStore.inMemory()
        let scanner = makeScanner(store: store, now: { now })

        let currentYear = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        // A year switch is a cache-key miss: the second call must reflect 2025
        // (its missing range starts in Jan 2025), not the cached 2026 result.
        let pastYear = try await scanner.issues(
            year: 2025,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        #expect(currentYear.map(\.id) != pastYear.map(\.id))
        #expect(pastYear.contains { issue in
            guard case let .backfill(range) = issue.resolution else { return false }
            return range.start.year == 2025
        })
    }

    @Test func invalidate_forcesRecompute() async throws {
        let now = Self.day(2026, 6, 15)
        let store = try SwiftDataStore.inMemory()
        let scanner = makeScanner(store: store, now: { now })

        let first = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        let dismissedID = try #require(first.first).id
        try await store.perform { try await store.setIssueDismissed(
            true,
            id: dismissedID,
            by: CurrentRecordingDevice.preview.id,
        ) }

        await scanner.invalidate()

        // After invalidation the next call recomputes despite being within the
        // interval, so the dismissal is reflected.
        let afterInvalidate = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        #expect(!afterInvalidate.contains { $0.id == dismissedID })
    }

    /// The original bug's fix at the scanner level: a committed store change
    /// drops the cache *out-of-band* via the observed `store.changes()` stream,
    /// so a `force: false` reader stays honest even when no session is alive to
    /// force a rescan (a headless background ingest). Uses the real
    /// `WhereServices` assembly — which wires `storeChanges: store.changes()`
    /// into the scanner — so a severed subscription would fail this test.
    ///
    /// Dismissing a returned key is the observable lever: within the throttle
    /// interval the throttle would normally keep serving it (see
    /// `issues_throttleServesCacheUntilIntervalElapses`), but the dismissal's
    /// own commit pings `store.changes()`, so the next non-forced scan —
    /// `now` unchanged — recomputes and drops it.
    @Test func storeChangeSignalInvalidatesCacheForHeadlessReaders() async throws {
        let fixedNow = Self.day(2026, 6, 15)
        let services = try makeServices(now: { fixedNow })
        let scanner = services.resolution

        let first = try await scanner.issues(
            year: 2026,
            primaryRegions: [.california],
            driftThresholdMeters: 10000,
        )
        let dismissedID = try #require(first.first).id

        // Commit through the journal exactly as a headless write would; this
        // pings `store.changes()`, which the scanner observes asynchronously to
        // drop its cache. No `force`, no `invalidate()` call, `now` unchanged.
        try await services.journal.dismissIssue(id: dismissedID)

        try await waitUntil {
            let issues = try await scanner.issues(
                year: 2026,
                primaryRegions: [.california],
                driftThresholdMeters: 10000,
            )
            return !issues.contains { $0.id == dismissedID }
        }
    }
}

@Sendable
private func waitUntil(
    timeout: Duration = .seconds(2),
    _ condition: @Sendable () async throws -> Bool,
) async throws {
    let deadline = ContinuousClock.now.advanced(by: timeout)
    while ContinuousClock.now < deadline {
        if try await condition() {
            return
        }
        try await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("waitUntil timed out")
}
