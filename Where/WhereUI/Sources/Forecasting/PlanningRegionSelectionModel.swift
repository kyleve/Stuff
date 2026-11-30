import Foundation
import Observation
import RegionKit
import WhereCore

/// Selects one supported destination without modifying automatic tracking.
@MainActor
@Observable
final class PlanningRegionSelectionModel {
    enum Purpose {
        case home
        case destination

        var suggestedTitle: LocalizedStringResource {
            switch self {
                case .home: .regionGroupUsedThisYear
                case .destination: .regionGroupVisitedOrPlanned
            }
        }
    }

    enum LoadState {
        case idle
        case loading(UUID)
        case loaded([PrimaryRegion])
        case failed(Error)
    }

    enum SelectionState {
        case idle
        case saving
        case failed(Error)
    }

    private enum VisitHistoryState {
        case idle
        case loaded(Set<Region>)
        case failed(Error, previous: Set<Region>?)

        var regions: Set<Region>? {
            switch self {
                case .idle: nil
                case let .loaded(regions): regions
                case let .failed(_, previous): previous
            }
        }
    }

    let report: YearReportModel
    let purpose: Purpose
    let available = PrimaryRegionDraft.supportedRegions
    var searchText = ""
    private(set) var loadState: LoadState = .idle
    private(set) var selectionState: SelectionState = .idle
    private var visitHistoryState: VisitHistoryState = .idle

    private static let logger = WhereLog.session(PlanningRegionSelectionModelLog.self)

    init(report: YearReportModel, purpose: Purpose) {
        self.report = report
        self.purpose = purpose
    }

    var trackedRegions: [Region]? {
        guard case let .loaded(regions) = loadState else { return nil }
        return regions.map(\.region)
    }

    var grouping: RegionGrouping {
        RegionGrouping(
            available: available,
            primary: trackedRegions ?? [],
            suggested: suggestedRegions,
        )
    }

    private var suggestedRegions: Set<Region> {
        switch purpose {
            case .home:
                return Set(report.report?.totals.keys.map(\.self) ?? [])
            case .destination:
                let planning = report.forecasts.planning
                let today = report.forecasts.today
                var regions = Set(planning.stays.lazy.filter { $0.departure.latest > today }
                    .map(\.region))
                if let home = planning.homeRegion {
                    regions.insert(home)
                }
                if let visited = visitHistoryState.regions {
                    regions.formUnion(visited)
                }
                return regions
        }
    }

    var isSaving: Bool {
        if case .saving = selectionState {
            return true
        }
        return false
    }

    var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var filteredRegions: [Region] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return available.filter { $0.localizedName.localizedCaseInsensitiveContains(query) }
    }

    func load() async {
        if case .loading = loadState {
            return
        }
        let request = UUID()
        loadState = .loading(request)
        do {
            let regions = try await report.services.primaryRegions()
            guard case .loading(request) = loadState else { return }
            guard !Task.isCancelled else {
                loadState = .idle
                return
            }
            loadState = .loaded(regions)
        } catch {
            guard case .loading(request) = loadState else { return }
            guard !Task.isCancelled else {
                loadState = .idle
                return
            }
            Self.logger.loadFailed(error: .restricted(.errorDetails, error))
            loadState = .failed(error)
        }
    }

    var pickerLoadFailure: Error? {
        switch purpose {
            case .home:
                if case let .failed(error) = loadState {
                    return error
                }
            case .destination:
                if case let .failed(error, _) = visitHistoryState {
                    return error
                }
        }
        return nil
    }

    /// Resolve the full visit history only while browsing stay destinations.
    func observePicker() async {
        if purpose == .home {
            if case .loaded = loadState {
                return
            }
            await load()
            return
        }
        let updates = report.services.dataChangeUpdates()
        await loadVisitedRegions()
        for await _ in updates {
            await loadVisitedRegions()
        }
    }

    func loadVisitedRegions() async {
        do {
            let history = try await report.services
                .regionVisitHistory(through: report.forecasts.today)
            guard !Task.isCancelled else { return }
            loadState = .loaded(history.primaryRegions)
            visitHistoryState = .loaded(history.visitedRegions)
        } catch {
            guard !Task.isCancelled else { return }
            Self.logger.loadFailed(error: .restricted(.errorDetails, error))
            visitHistoryState = .failed(error, previous: visitHistoryState.regions)
        }
    }

    func select(
        _ region: Region,
        commit: @MainActor (Region) async throws -> Void,
    ) async -> Bool {
        guard !isSaving else { return false }
        selectionState = .saving
        do {
            try await commit(region)
            selectionState = .idle
            return true
        } catch {
            selectionState = .failed(error)
            return false
        }
    }
}
