import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@testable import WhereUI

@MainActor
@Suite(.serialized)
struct CalendarAttachmentTests {
    private let day = CalendarDay(year: 2026, month: 10, day: 14)

    private func report(
        store: TestStore,
        timeZone: TimeZone = TimeZone(identifier: "America/Los_Angeles")!,
    ) -> YearReportModel {
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            aggregator: DayAggregator(timeZone: timeZone),
        )
        return YearReportModel(
            services: services,
            selectedYear: day.year,
            preferences: makePreferences(),
        )
    }

    private func document() throws -> Evidence {
        let date = try Date("2026-10-14T23:30:00-07:00", strategy: .iso8601)
        return Evidence(kind: .document, capturedAt: date, note: "Hotel", contentType: .plainText)
    }

    private func moveToNextDay(_ item: Evidence, in report: YearReportModel) async throws {
        let moved = Evidence(
            id: item.id,
            kind: item.kind,
            capturedAt: day.adding(days: 1).startOfDay(in: report.services.evidence.calendar),
            contentType: .plainText,
        )
        try await report.services.journal.addEvidence(moved, blob: Data("next day".utf8))
    }

    @Test func calendarDatesUseGroupingZoneForLabelsAndHeadings() throws {
        let report = try report(store: TestStore())
        let item = try document()
        let calendar = report.services.evidence.calendar
        var eastern = calendar
        eastern.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        #expect(CalendarDay(from: item.capturedAt, in: eastern) == day.adding(days: 1))
        let label = WhereFormat.evidenceRowAccessibility(
            kind: item.kind,
            date: item.capturedAt,
            calendar: calendar,
        )
        let date = day.startOfDay(in: calendar)
        let format = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
        #expect(label.contains(date.formatted(format.month(.wide).day().year())))
        for style in [Date.FormatStyle.DateStyle.abbreviated, .complete] {
            let text = WhereFormat.evidenceCapture(
                item.capturedAt,
                style: style,
                calendar: calendar,
            )
            let expected = item.capturedAt.formatted(Date.FormatStyle(
                date: style,
                time: .shortened,
                calendar: calendar,
                timeZone: calendar.timeZone,
            ))
            #expect(text == expected)
        }
    }

    @Test(arguments: ["America/Los_Angeles", "America/New_York"])
    func settingsUsesTheGroupingDayInTheRowAndDetail(timeZoneID: String) async throws {
        let timeZone = try #require(TimeZone(identifier: timeZoneID))
        let report = try report(store: TestStore(), timeZone: timeZone)
        let item = try document()
        try await report.services.journal.addEvidence(item)
        let calendar = report.services.evidence.calendar
        let label = WhereFormat.evidenceRowAccessibility(
            kind: item.kind,
            date: item.capturedAt,
            calendar: calendar,
        )
        let heading = WhereFormat.evidenceCapture(
            item.capturedAt,
            style: .complete,
            calendar: calendar,
        )
        let list = NavigationStack { EvidenceListView(report: report) }.whereBroadwayRoot()
        try await show(UIHostingController(rootView: list)) { host in
            let row = try await visibleElement(label, in: host.view)
            try #require(row.accessibilityActivate())
            _ = try await visibleElement(heading, in: host.view)
        }
    }

    @Test func unrelatedWritesKeepThePreviewOnlyWithinTheSameActivation() async throws {
        let report = try report(store: TestStore())
        let item = try document()
        let file = Data("original".utf8)
        try await report.services.journal.addEvidence(item, blob: file)
        await report.activate()
        defer { report.deactivate() }
        let model = CalendarAttachmentModel(day: day, itemID: item.id, report: report)
        await model.load()

        let other = Evidence(kind: .photo, capturedAt: item.capturedAt, contentType: .image)
        try await report.services.journal.addEvidence(other)
        try await waitForAsync { report.evidenceByDay[day]?.count == 2 }
        guard case let .loaded(detail, revision) = model.state else {
            Issue.record("An unrelated write reset the preview")
            return
        }
        #expect(detail.blob == file)
        #expect(revision != report.activeAttachmentRevision)

        report.deactivate()
        await report.activate()
        guard case .loading = model.state else {
            Issue.record("Matching metadata alone cannot validate bytes across activations")
            return
        }
    }

    @Test func oldBytesAreHiddenWhileAMovedItemAwaitsRevalidation() async throws {
        let store = try TestStore()
        let report = report(store: store)
        let item = try document()
        try await report.services.journal.addEvidence(item, blob: Data("original".utf8))
        await report.activate()
        defer { report.deactivate() }
        let model = CalendarAttachmentModel(day: day, itemID: item.id, report: report)
        await model.load()
        guard case .loaded = model.state else {
            Issue.record("Expected the original detail")
            return
        }
        try await moveToNextDay(item, in: report)
        try await waitForAsync { report.evidenceByDay[day] == nil }
        guard case .loading = model.state else {
            Issue.record("The old day still displays the moved document")
            return
        }
        await model.load()
        guard case .unavailable = model.state else {
            Issue.record("The moved item should be unavailable on the original day")
            return
        }
    }

    @Test func movedItemCannotOpenFromAStaleDayList() async throws {
        let store = try TestStore()
        let report = report(store: store)
        let item = try document()
        try await report.services.journal.addEvidence(item)
        await report.activate()
        defer { report.deactivate() }
        let refresh = TestStore.OperationGate()
        await store.gateNextEvidenceRead(with: refresh)
        try await moveToNextDay(item, in: report)
        await refresh.waitUntilReached()
        #expect(report.evidenceByDay[day]?.first?.id == item.id)
        let model = CalendarAttachmentModel(day: day, itemID: item.id, report: report)
        let reconciliation = TestStore.OperationGate()
        await store.gateNextEvidenceRead(with: reconciliation)
        let viewer = Task { await model.load() }
        await reconciliation.waitUntilReached()
        // Back or Done cancels the detail task while the observer's earlier
        // read and the list reconciliation are both waiting to finish.
        viewer.cancel()
        await reconciliation.release()
        await viewer.value
        let updatedBeforeObserverReturned = report.evidenceByDay[day] == nil
        await refresh.release()
        #expect(updatedBeforeObserverReturned)
        guard case .unavailable = model.state else {
            Issue.record("The moved item must not open under the old date")
            return
        }
        #expect(report.evidenceByDay[day] == nil)
        #expect(await store.blobReadCount == 0)
    }

    @Test func retryWinsOverLateFileFailureAndCancelledLoad() async throws {
        let store = try TestStore()
        let report = report(store: store)
        let item = try document()
        try await report.services.journal.addEvidence(item)
        await report.activate()
        defer { report.deactivate() }
        let model = CalendarAttachmentModel(day: day, itemID: item.id, report: report)
        await store.failNextBlobRead()
        await model.load()
        guard case .failed = model.state else {
            Issue.record("A failed file read cannot be presented as a note")
            return
        }
        let pending = TestStore.OperationGate()
        await store.failNextBlobRead()
        await store.gateNextBlobRead(with: pending)
        let late = Task { await model.load() }
        await pending.waitUntilReached()
        await model.load()
        await pending.release()
        await late.value
        let cancelled = TestStore.OperationGate()
        await store.failNextBlobRead()
        await store.gateNextBlobRead(with: cancelled)
        let obsolete = Task { await model.load() }
        await cancelled.waitUntilReached()
        obsolete.cancel()
        await cancelled.release()
        await obsolete.value
        guard case let .loaded(detail, _) = model.state else {
            Issue.record("Older results replaced the successful note")
            return
        }
        #expect(detail.evidence.note == item.note)
        #expect(detail.blob == nil)
    }

    @Test(arguments: [false, true])
    func bothEntryPathsRevalidateAnOpenFileAfterAWrite(multipleItems: Bool) async throws {
        let store = try TestStore()
        let report = report(store: store)
        let item = try document()
        try await report.services.journal.addEvidence(item, blob: Data("first file".utf8))
        if multipleItems {
            let second = Evidence(
                kind: item.kind,
                capturedAt: item.capturedAt,
                note: "Train",
                contentType: .plainText,
            )
            try await report.services.journal.addEvidence(second)
        }
        await report.activate()
        defer { report.deactivate() }
        let viewer = CalendarAttachmentsView(day: day, report: report).whereBroadwayRoot()
        try await show(UIHostingController(rootView: viewer)) { host in
            if multipleItems {
                let label = WhereFormat.evidenceRowAccessibility(
                    kind: item.kind,
                    date: item.capturedAt,
                    calendar: report.services.evidence.calendar,
                )
                _ = try await visibleElement(label, in: host.view)
                let rows = HostedAccessibility.objects(in: host.view).filter {
                    $0.accessibilityLabel?.contains(label) == true
                }
                let row = try #require(rows
                    .first { $0.accessibilityValue?.contains("Hotel") == true })
                #expect(rows.contains { $0.accessibilityValue?.contains("Train") == true })
                #expect(await store.blobReadCount == 0)
                try #require(row.accessibilityActivate())
            }
            _ = try await visibleElement("first file", in: host.view)
            #expect(await store.blobReadCount == 1)
            try await report.services.journal.addEvidence(item, blob: Data("replacement file".utf8))
            _ = try await visibleElement("replacement file", in: host.view)

            report.deactivate()
            try await moveToNextDay(item, in: report)
            await report.activate()
            _ = try await visibleElement(String(localized: .evidenceDayUnavailable), in: host.view)
            #expect(await store.blobReadCount == 2)
        }
    }

    private func visibleElement(_ label: String, in view: UIView) async throws -> NSObject {
        var element: NSObject?
        try await waitForAsync {
            element = HostedAccessibility.objects(in: view).first {
                $0.accessibilityLabel?.contains(label) == true
            }
            return element != nil
        }
        return try #require(element)
    }
}
