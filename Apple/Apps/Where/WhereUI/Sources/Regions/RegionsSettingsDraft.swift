import Observation
import WhereCore

/// Stages device-local welcome choices beside the synced region edits until Done.
@MainActor
@Observable
final class RegionsSettingsDraft {
    let regions: PrimaryRegionDraft
    var welcomeScope: RegionWelcomeScope
    private let initialRegions: [PrimaryRegion]?
    private let initialScope: RegionWelcomeScope
    #if DEBUG
        var resetsWelcomeCard = false
    #endif

    init(existing: [PrimaryRegion]?, welcomeScope: RegionWelcomeScope) {
        let regions = PrimaryRegionDraft(existing: existing ?? [])
        self.regions = regions
        initialRegions = existing.map { _ in regions.desiredPrimaryRegions }
        initialScope = welcomeScope
        self.welcomeScope = welcomeScope
    }

    var canEditRegions: Bool {
        initialRegions != nil
    }

    private var hasRegionChanges: Bool {
        guard let initialRegions else { return false }
        return regions.desiredPrimaryRegions != initialRegions
    }

    var canSave: Bool {
        if hasRegionChanges {
            return regions.hasSelection
        }
        #if DEBUG
            if resetsWelcomeCard {
                return true
            }
        #endif
        return regions.hasSelection || welcomeScope != initialScope
    }

    func save(using report: YearReportModel) async throws {
        if hasRegionChanges {
            try await report.services.setPrimaryRegions(regions.desiredPrimaryRegions)
        }
        if welcomeScope != initialScope {
            await report.setRegionWelcomeScope(welcomeScope)
        }
        #if DEBUG
            if resetsWelcomeCard, welcomeScope != .none {
                await report.resetLocationWelcome()
            }
        #endif
    }
}
