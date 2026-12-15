import Foundation
import Observation
import RegionKit
import WhereCore

/// Scene-scoped mirror of the synced itinerary. Core owns date projections and
/// estimates; committed store changes are the only production refresh path.
@MainActor
@Observable
final class LocationForecastModel {
    private enum LoadState {
        case idle
        case loading(previous: PlanningSnapshot?)
        case loaded(PlanningSnapshot)
        case failed(previous: PlanningSnapshot?, error: Error)

        var snapshot: PlanningSnapshot? {
            switch self {
                case .idle: nil
                case let .loading(previous), let .failed(previous, _): previous
                case let .loaded(snapshot): snapshot
            }
        }
    }

    private var loadState: LoadState = .idle
    // Awaited reads can finish out of order. Only the newest request may publish
    // success or failure; cancellation before a read does not supersede it.
    private var refreshSequence: UInt64 = 0
    private let services: WhereServices
    private let calendar: Calendar
    private let now: @Sendable () -> Date
    private static let logger = WhereLog.session(LocationForecastModelLog.self)

    init(services: WhereServices, calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.services = services
        self.calendar = calendar
        self.now = now
    }

    var planning: PlanningSnapshot {
        loadState.snapshot ?? PlanningSnapshot(stays: [], homeRegion: nil)
    }

    var hasLoaded: Bool {
        loadState.snapshot != nil
    }

    var isLoading: Bool {
        switch loadState {
            case .loading: true
            case .idle, .loaded, .failed: false
        }
    }

    var loadFailure: Error? {
        switch loadState {
            case let .failed(_, error): error
            case .idle, .loading, .loaded: nil
        }
    }

    var today: CalendarDay {
        CalendarDay(from: now(), in: calendar)
    }

    /// If a scene refresh supersedes the planner's read, wait for its result.
    /// A previous snapshot shown during loading can predate the last save.
    func refreshedPlanning() async -> PlanningSnapshot? {
        await refresh()
        for await state in Observations({ self.loadState }) {
            switch state {
                case .loading: continue
                case let .loaded(snapshot): return snapshot
                case .idle, .failed: return nil
            }
        }
        return nil
    }

    func refresh() async {
        guard !Task.isCancelled else { return }
        refreshSequence += 1
        let sequence = refreshSequence
        let previous = loadState.snapshot
        loadState = .loading(previous: previous)
        // This read serves the scene, even if its requesting sheet disappears.
        // Only a newer read can supersede its success or failure.
        do {
            let snapshot = try await services.plannedStays.snapshot()
            guard sequence == refreshSequence else { return }
            loadState = .loaded(snapshot)
        } catch {
            guard sequence == refreshSequence else { return }
            Self.logger.loadFailed(error: .restricted(.errorDetails, error))
            loadState = .failed(previous: previous, error: error)
        }
    }

    func primaryRegionForecast(
        for region: Region,
        in details: YearReportDetails?,
    ) -> LocationForecast? {
        guard hasLoaded, let details, region != .other, details.primaryRegions.contains(region)
        else { return nil }
        return LocationForecast.estimate(
            region: region,
            report: details.report,
            asOf: now(),
            calendar: calendar,
            planning: planning,
        )
    }

    /// Each saved region's estimate accounts for stays at every destination.
    func primaryRegionForecasts(in details: YearReportDetails?) -> [LocationForecast] {
        guard let details else { return [] }
        return details.primaryRegions.compactMap {
            primaryRegionForecast(for: $0, in: details)
        }.filter { $0.estimatedTotalDays.upper > 0 }.sorted {
            if $0.estimatedTotalDays.upper != $1.estimatedTotalDays.upper {
                return $0.estimatedTotalDays.upper > $1.estimatedTotalDays.upper
            }
            return $0.region.rawValue < $1.region.rawValue
        }
    }

    func plannedPresence(on day: CalendarDay) -> PlanningDayPresence {
        planning.plannedPresence(on: day, asOf: today)
    }

    func plannedIntervals(intersecting year: Int) -> [PlannedStayInterval] {
        planning.stayIntervals(intersecting: year, asOf: today)
    }

    func homeIntervals(intersecting year: Int) -> [PlannedHomeInterval] {
        planning.homeIntervals(intersecting: year, asOf: today)
    }

    func plannedRegionSummaries(in month: CalendarMonth) -> [PlanningRegionSummary] {
        guard let first = month.days.first, let last = month.days.last else { return [] }
        let start = CalendarDay(from: first.date, in: calendar)
        let end = CalendarDay(from: last.date, in: calendar)
        return planning.regionSummaries(in: start ... end, asOf: today)
    }

    func create(stay: PlannedStay) async throws {
        do { try await services.plannedStays.create(stay) }
        catch {
            Self.logger.saveFailed(error: .restricted(.errorDetails, error))
            throw error
        }
    }

    func update(_ edit: PlannedStayEdit) async throws {
        do { try await services.plannedStays.update(edit) }
        catch {
            Self.logger.saveFailed(error: .restricted(.errorDetails, error))
            throw error
        }
    }

    func delete(stayID: PlannedStay.ID) async throws {
        do { try await services.plannedStays.delete(stayID: stayID) }
        catch {
            Self.logger.clearFailed(error: .restricted(.errorDetails, error))
            throw error
        }
    }

    func setHomeRegion(_ region: Region?) async throws {
        do { try await services.plannedStays.setHomeRegion(region) }
        catch {
            Self.logger.saveFailed(error: .restricted(.errorDetails, error))
            throw error
        }
    }
}

#if DEBUG
    extension LocationForecastModel {
        @_spi(Testing) public func setPlanning(_ planning: PlanningSnapshot) {
            loadState = .loaded(planning)
        }
    }
#endif
