import Foundation
import RegionKit
import SwiftData
import Testing
@_spi(Testing) @testable import WhereCore

/// The store's primary-region view: the same tracked-region rows, surfaced with
/// their picked ``RegionAppearance`` and pick order for the picker/customization
/// UI.
struct PrimaryRegionStoreTests {
    private func appearance(_ color: RegionColorToken, _ emoji: String, _ symbol: RegionSymbol)
        -> RegionAppearance
    {
        RegionAppearance(color: color, emoji: emoji, symbolName: symbol)
    }

    @Test func defaultsMirrorTheTrackedFallbackWhenNoRows() async throws {
        let store = try SwiftDataStore.inMemory()
        let primary = try await store.primaryRegions()
        #expect(Set(primary.map(\.region)) == SwiftDataStore.defaultTrackedRegions)
        #expect(primary.allSatisfy { $0.appearance == nil })
        #expect(primary.allSatisfy { $0.changedByDeviceID == nil })
        #expect(try await store.persistedPrimaryRegions().isEmpty)
        let state = try await store.onboardingRegionState()
        #expect(!state.hasSavedRegions)
        #expect(state.storeID == store.openingID)
        #expect(state.generationID == .initial)
        // Order is dense and canonical (0..<n) so the customization step has a
        // stable sequence.
        #expect(primary.map(\.order) == Array(0 ..< primary.count))
    }

    private func pick(_ region: Region, _ appearance: RegionAppearance?, _ order: Int)
        -> PrimaryRegion
    {
        PrimaryRegion(region: region, appearance: appearance, order: order)
    }

    @Test func onboardingDistinguishesSavedDefaultsFromDisplayDefaults() async throws {
        let store = try SwiftDataStore.inMemory()
        let defaults = try await store.primaryRegions()
        try await store.perform {
            try await store.setPrimaryRegions(defaults, changedBy: WhereCoreTestSupport.authorID)
        }
        #expect(try await store.onboardingRegionState().hasSavedRegions)

        let replacement = try await store.perform {
            try await store.rotateDataGeneration(
                reason: .backupReplace,
                changedBy: WhereCoreTestSupport.authorID,
                at: Date(timeIntervalSinceReferenceDate: 1),
            )
        }
        let state = try await store.onboardingRegionState()
        #expect(state.generationID == replacement.id)
        #expect(!state.hasSavedRegions)
    }

    @Test func onboardingRecognizesAnUnfamiliarChoiceWithoutRewritingIt() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let context = ModelContext(container)
        context.insert(SDTrackedRegion(
            regionID: "unfamiliar",
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        ))
        try context.save()
        #expect(try await store.persistedPrimaryRegions().isEmpty)
        #expect(try await store.onboardingRegionState().hasSavedRegions)
        let result = try await store.saveInitialPrimaryRegions(
            [pick(.newYork, nil, 0)],
            changedBy: RecordingDeviceID(rawValue: UUID()),
            expectedDataGenerationID: .initial,
        )
        #expect(result == .alreadyChosen)
        let reader = ModelContext(container)
        let rows = try reader.fetch(FetchDescriptor<SDTrackedRegion>())
        #expect(rows.map(\.regionID) == ["unfamiliar"])
        #expect(rows.first?.changedByDeviceID == WhereCoreTestSupport.authorID.rawValue)
    }

    @Test func anotherOpeningOfTheSameHistoryCannotFinishSetup() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let original = SwiftDataStore(modelContainer: container)
        let state = try await original.onboardingRegionState()
        let reopened = SwiftDataStore(modelContainer: container)
        let services = WhereServices.forTesting(
            store: reopened,
            locationSource: ScriptedLocationSource(),
        )

        let draft = [pick(.ontario, nil, 0)]
        #expect(try await !services.finishOnboardingRegions([], from: state))
        #expect(try await !services.finishOnboardingRegions(draft, from: state))
        #expect(try await reopened.persistedPrimaryRegions().isEmpty)
        await services.shutdown()
    }

    @Test func firstSelectionCanBeRetriedWithoutReplacingTheOriginalChoices() async throws {
        let store = try SwiftDataStore.inMemory()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
        )
        let state = try await services.onboardingRegionState()
        let look = appearance(.red, "🍁", .starFill)
        let draft = [pick(.ontario, look, 0), pick(.newYork, nil, 1)]
        #expect(try await services.finishOnboardingRegions(draft, from: state))
        let saved = try await store.persistedPrimaryRegions()
        #expect(saved.map(\.region) == [.ontario, .newYork])
        #expect(saved.map(\.appearance) == [look, nil])
        #expect(saved.map(\.order) == [0, 1])
        #expect(saved.allSatisfy { $0.changedByDeviceID == services.recording.currentDevice.id })

        // A lost acknowledgement can cause a retry after the original save succeeded.
        #expect(try await !services.finishOnboardingRegions(draft, from: state))
        #expect(try await store.persistedPrimaryRegions() == saved)
        await services.shutdown()
    }

    @Test func aRemovedInstallationCannotPublishItsFirstSelection() async throws {
        let store = try SwiftDataStore.inMemory()
        let device = WhereCoreTestSupport.authorID
        try await store.perform {
            try await store.addRecordingDeviceRemoval(.init(
                id: .init(rawValue: UUID()),
                deviceID: device,
                removedAt: Date(),
                removedByDeviceID: .init(rawValue: UUID()),
            ))
        }
        await #expect(throws: RecordingPersistenceError.currentDeviceRemoved(device)) {
            try await store.saveInitialPrimaryRegions(
                [pick(.newYork, nil, 0)],
                changedBy: device,
                expectedDataGenerationID: .initial,
            )
        }
        #expect(try await store.persistedPrimaryRegions().isEmpty)
    }

    @Test func firstSelectionRejectsAnEmptyReplacementHistory() async throws {
        let store = try SwiftDataStore.inMemory()
        let state = try await store.onboardingRegionState()
        try await store.perform {
            _ = try await store.rotateDataGeneration(
                reason: .accountReset,
                changedBy: WhereCoreTestSupport.authorID,
                at: Date(timeIntervalSinceReferenceDate: 2),
            )
        }
        await #expect(throws: RecordingPersistenceError.dataGenerationChanged) {
            try await store.saveInitialPrimaryRegions(
                [pick(.newYork, nil, 0)],
                changedBy: WhereCoreTestSupport.authorID,
                expectedDataGenerationID: state.generationID,
            )
        }
        #expect(try await store.persistedPrimaryRegions().isEmpty)
    }

    @Test func anImportDuringTheFirstSaveDiscardsTheDraft() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let local = SwiftDataStore(modelContainer: container)
        let remote = SwiftDataStore(modelContainer: container)
        let author = RecordingDeviceID(rawValue: UUID())
        let ontario = pick(.ontario, appearance(.red, "🍁", .starFill), 0)

        // Nest the save to put a second writer exactly between staging and commit.
        await #expect(throws: WhereStoreReadConflictError.changedDuringTransaction) {
            try await local.perform {
                _ = try await local.saveInitialPrimaryRegions(
                    [pick(.newYork, nil, 0)],
                    changedBy: WhereCoreTestSupport.authorID,
                    expectedDataGenerationID: .initial,
                )
                try await remote.perform {
                    try await remote.setPrimaryRegions([ontario], changedBy: author)
                }
            }
        }
        let retry = try await local.saveInitialPrimaryRegions(
            [pick(.newYork, nil, 0)],
            changedBy: WhereCoreTestSupport.authorID,
            expectedDataGenerationID: .initial,
        )
        #expect(retry == .alreadyChosen)
        let saved = try await local.persistedPrimaryRegions()
        #expect(saved.map(\.region) == [.ontario])
        #expect(saved.first?.changedByDeviceID == author)
        #expect(saved.first?.appearance == ontario.appearance)
    }

    @Test func onboardingRejectsMissingAuthorshipEvenAfterAValidRow() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let context = ModelContext(container)
        context.insert(SDTrackedRegion(
            regionID: Region.france.rawValue,
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        ))
        let invalid = SDTrackedRegion()
        invalid.regionID = Region.newYork.rawValue
        context.insert(invalid)
        try context.save()
        await #expect(throws: ActionAttributionError.missingAuthor) {
            try await store.onboardingRegionState()
        }
    }

    @Test func replacePersistsAppearanceAndOrder() async throws {
        let store = try SwiftDataStore.inMemory()
        let texas = try #require(Region(rawValue: "us-TX"))
        let caLook = appearance(.orange, "🌴", .sunMaxFill)
        let txLook = appearance(.red, "🤠", .starFill)
        try await store.perform {
            try await store.setPrimaryRegions([
                pick(.california, caLook, 0),
                pick(texas, txLook, 1),
            ], changedBy: WhereCoreTestSupport.authorID)
        }

        let primary = try await store.primaryRegions()
        #expect(primary.map(\.region) == [.california, texas])
        #expect(primary.map(\.appearance) == [caLook, txLook])
        // The primary set is the tracked set.
        #expect(try await store.trackedRegions() == [.california, texas])
    }

    @Test func retiredCountryIDLeavesOtherPicksAndAppearancesIntact() async throws {
        let store = try SwiftDataStore.inMemory()
        let formerChoice = try JSONDecoder().decode(Region.self, from: Data(#""canada""#.utf8))
        let look = appearance(.red, "🍁", .starFill)
        try await store.perform {
            try await store.setPrimaryRegions([
                pick(.ontario, look, 0),
                pick(formerChoice, nil, 1),
                pick(.newYork, nil, 2),
            ], changedBy: WhereCoreTestSupport.authorID)
        }
        let primary = try await store.primaryRegions()
        #expect(primary.map(\.region) == [.ontario, .newYork])
        #expect(primary.map(\.appearance) == [look, nil])
        #expect(try await store.trackedRegions() == [.ontario, .newYork])
    }

    @Test func aSecondEditorOnlyAuthorsChangedRegionChoices() async throws {
        let store = try SwiftDataStore.inMemory()
        let first = RecordingDeviceID(rawValue: UUID())
        let second = RecordingDeviceID(rawValue: UUID())
        let california = pick(.california, nil, 0)
        try await store.perform {
            try await store.setPrimaryRegions(
                [california, pick(.ontario, nil, 1)],
                changedBy: first,
            )
        }
        let look = appearance(.red, "🍁", .starFill)
        try await store.perform {
            try await store.setPrimaryRegions(
                [california, pick(.newYork, nil, 1), pick(.ontario, look, 2)],
                changedBy: second,
            )
        }
        let result = try await store.persistedPrimaryRegions()
        #expect(result.map(\.region) == [.california, .newYork, .ontario])
        #expect(result.map(\.changedByDeviceID) == [first, second, second])
    }

    @Test func replaceOverwritesAnExistingRowLook() async throws {
        let store = try SwiftDataStore.inMemory()
        let first = appearance(.orange, "🌴", .sunMaxFill)
        let second = appearance(.indigo, "🌉", .building2Fill)
        try await store.perform {
            try await store.setPrimaryRegions(
                [pick(.california, first, 0)],
                changedBy: WhereCoreTestSupport.authorID,
            )
        }
        try await store.perform {
            try await store.setPrimaryRegions(
                [pick(.california, second, 3)],
                changedBy: WhereCoreTestSupport.authorID,
            )
        }
        let primary = try await store.primaryRegions()
        #expect(primary.count == 1)
        #expect(primary.first?.appearance == second)
        #expect(primary.first?.order == 3)
    }

    @Test func replaceRemovesOmittedRegions() async throws {
        let store = try SwiftDataStore.inMemory()
        let texas = try #require(Region(rawValue: "us-TX"))
        try await store.perform {
            try await store.setPrimaryRegions([
                pick(.california, appearance(.orange, "🌴", .sunMaxFill), 0),
                pick(texas, appearance(.red, "🤠", .starFill), 1),
            ], changedBy: WhereCoreTestSupport.authorID)
        }
        // Re-committing without California removes it by omission.
        try await store.perform {
            try await store.setPrimaryRegions([
                pick(texas, appearance(.red, "🤠", .starFill), 0),
            ], changedBy: WhereCoreTestSupport.authorID)
        }
        #expect(try await store.primaryRegions().map(\.region) == [texas])
        #expect(try await store.trackedRegions() == [texas])
    }

    @Test func trackedWithoutAppearanceResolvesToNilLook() async throws {
        let store = try SwiftDataStore.inMemory()
        try await store.perform {
            try await store.setPrimaryRegions(
                [pick(.california, nil, 0)],
                changedBy: WhereCoreTestSupport.authorID,
            )
        }
        let primary = try await store.primaryRegions()
        #expect(primary.map(\.region) == [.california])
        #expect(primary.first?.appearance == nil)
    }
}
