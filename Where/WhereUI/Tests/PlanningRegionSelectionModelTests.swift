import Foundation
import RegionKit
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@testable import WhereUI

@MainActor
struct PlanningRegionSelectionModelTests {
    @Test func destinationSearchIncludesSupportedUntrackedRegions() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        try await report.services.setPrimaryRegions([
            PrimaryRegion(region: .california, appearance: nil, order: 0),
        ])
        let model = PlanningRegionSelectionModel(report: report, purpose: .destination)
        await model.load()
        #expect(model.trackedRegions == [.california])
        #expect(model.available == PrimaryRegionDraft.supportedRegions)
        #expect(model.grouping.primary == [.california])
        #expect(model.grouping.other.contains(.newYork))
        let nunavut = try #require(Region(rawValue: "ca-NU"))
        model.searchText = "Nunavut"
        #expect(model.filteredRegions == [nunavut])
        model.searchText = "Canada"
        #expect(model.filteredRegions.isEmpty)
        #expect(!model.available.contains(.europeanUnion))
        #expect(!model.available.contains(.other))
        model.searchText = "  New York \n"
        #expect(model.filteredRegions == [.newYork])
        #expect(try await report.services.primaryRegions().map(\.region) == [.california])
    }

    @Test func destinationGroupsPastVisitsAndFutureEstimatesOnce() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let texas = try #require(Region(rawValue: "us-TX"))
        let florida = try #require(Region(rawValue: "us-FL"))
        let today = PlanningTestSupport.today
        try await report.services.setPrimaryRegions([
            PrimaryRegion(region: .california, appearance: nil, order: 0),
        ])
        try await report.services.journal.addManualDay(
            date: today.adding(days: -400).startOfDay(in: report.calendar),
            regions: [.newYork, .california, texas],
            audit: nil,
        )
        for region in [Region.ontario, .california, texas] {
            try await report.forecasts.create(stay: PlanningTestSupport.stay(
                region: region,
                from: today.adding(days: 400),
                through: today.adding(days: 405),
            ))
        }
        let past = try #require(Region(rawValue: "us-WA"))
        try await report.forecasts.create(stay: PlanningTestSupport.stay(
            region: past,
            from: today.adding(days: -7),
            through: today,
        ))
        try await report.forecasts.setHomeRegion(florida)

        let editor = PlannedStayEditorModel(report: report, mode: .new(initialRegion: nil))
        await editor.load()
        let picker = editor.regionSelection
        await picker.loadVisitedRegions()

        let grouping = picker.grouping
        let expected: Set<Region> = [.newYork, .ontario, texas, florida]
        #expect(grouping.primary == [.california])
        #expect(grouping.suggested == picker.available.filter(expected.contains))
        #expect(grouping.other.contains(past))
        #expect(Set(grouping.other).isDisjoint(with: expected))

        let home = PlanningRegionSelectionModel(report: report, purpose: .home)
        await report.refresh()
        await home.load()
        #expect(home.grouping.suggested.isEmpty)
    }

    @Test func failedHomeSelectionRemainsVisibleAndCanBeRetried() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let model = PlanningRegionSelectionModel(report: report, purpose: .home)
        let original = NSError(
            domain: "PlanningStore",
            code: 42,
            userInfo: [NSLocalizedDescriptionKey: "Home could not be saved"],
        )
        let saved = await model.select(.newYork) { _ in throw original }
        #expect(!saved)
        guard case let .failed(error) = model.selectionState else {
            Issue.record("The region picker must keep the failed selection visible")
            return
        }
        #expect(error as NSError === original)
        #expect(!model.isSaving)
        let retried = await model.select(.newYork) { region in
            try await report.forecasts.setHomeRegion(region)
        }
        #expect(retried)
        guard case .idle = model.selectionState else {
            Issue.record("A successful retry must clear the selection failure")
            return
        }
        #expect(try await report.services.plannedStays.snapshot().homeRegion == .newYork)
    }

    @Test func changingTrackedRegionsRegroupsVisitsWhileBrowsing() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        try await report.services.setPrimaryRegions([
            PrimaryRegion(region: .california, appearance: nil, order: 0),
        ])
        try await report.services.journal.addManualDay(
            date: report.referenceDate,
            regions: [.ontario, .california],
            audit: nil,
        )
        let picker = PlanningRegionSelectionModel(report: report, purpose: .destination)
        let observation = Task { await picker.observePicker() }
        defer { observation.cancel() }
        try await waitForAsync { picker.grouping.suggested == [.ontario] }

        try await report.services.setPrimaryRegions([
            PrimaryRegion(region: .ontario, appearance: nil, order: 0),
        ])
        try await waitForAsync { picker.grouping.primary == [.ontario] }
        #expect(picker.trackedRegions == [.ontario])
        #expect(picker.grouping.suggested == [.california])
    }

    @Test func failedHistoryRefreshKeepsTheLastVisitSuggestions() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        try await report.services.journal.addManualDay(
            date: report.referenceDate,
            regions: [.ontario],
            audit: nil,
        )
        let picker = PlanningRegionSelectionModel(report: report, purpose: .destination)
        await picker.loadVisitedRegions()
        #expect(picker.grouping.suggested == [.ontario])

        await store.failSamples()
        await picker.loadVisitedRegions()
        #expect(picker.pickerLoadFailure is SampleReadFailure)
        #expect(picker.grouping.suggested == [.ontario])
    }
}
