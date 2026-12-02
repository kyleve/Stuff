import Foundation
import RegionKit

/// The read-only catalog enrichment seam used by the scene's Elsewhere model.
public protocol ElsewhereResolving: Sendable {
    func resolve(_ input: ElsewhereInput) async throws -> ElsewhereReport
}

/// Resolves only automatically attributed Other observations. Geometry is loaded
/// lazily on this actor, off the main actor and shared with live welcome lookups.
public actor ElsewhereResolver: ElsewhereResolving {
    private var catalog: (any RegionAttributing)?
    private static let logger = WhereLog.reporting(ElsewhereResolverLog.self)

    public init() {}

    @_spi(Testing)
    public init(catalog: any RegionAttributing) {
        self.catalog = catalog
    }

    public func resolve(_ input: ElsewhereInput) async throws -> ElsewhereReport {
        try Self.logger.measure(.resolve, budget: .seconds(1)) {
            try resolveSnapshot(input)
        }
    }

    private func resolveSnapshot(_ input: ElsewhereInput) throws -> ElsewhereReport {
        try Task.checkCancellation()
        let originalDays = Dictionary(uniqueKeysWithValues: input.report.days.map { ($0.day, $0) })
        var daysByRegion: [Region: Set<CalendarDay>] = [:]
        var resolvedHistory: [AttributedLocationSample] = []
        try forEachVisit(
            history: input.history,
            manualDays: input.manualDays,
            primaryRegions: input.primaryRegions,
            calendar: input.calendar,
        ) { day, regions, sample in
            guard originalDays[day] != nil else { return }
            let otherRegions = regions.subtracting(input.primaryRegions)
            for region in otherRegions {
                daysByRegion[region, default: []].insert(day)
            }
            if let sample, !otherRegions.isEmpty {
                resolvedHistory.append(AttributedLocationSample(
                    sample: sample,
                    regions: otherRegions,
                ))
            }
        }

        let aggregator = DayAggregator(calendar: input.calendar, timeZone: input.calendar.timeZone)
        let locations = aggregator.locations(in: Set(daysByRegion.keys), history: resolvedHistory)
        let representatives = aggregator.representativeCoordinates(history: resolvedHistory)
        let regions = Region.inCanonicalOrder(daysByRegion.keys).map { region in
            ElsewhereRegion(
                region: region,
                days: (daysByRegion[region] ?? []).sorted().compactMap { originalDays[$0] },
                locations: locations[region] ?? [],
                // Other may be an explicit assertion. Keep its recorded map points,
                // but do not infer a more specific teaser from those coordinates.
                representativeCoordinate: region == .other ? nil : representatives[region],
            )
        }
        try Task.checkCancellation()
        return ElsewhereReport(year: input.report.year, regions: regions)
    }

    /// Distinct named regions across all supplied days, including catalog-resolved visits.
    func visitedRegions(
        history: LocationHistoryProjection,
        manualDays: [DayPresence],
        primaryRegions: Set<Region>,
        calendar: Calendar,
    ) throws -> Set<Region> {
        var visited: Set<Region> = []
        try forEachVisit(
            history: history,
            manualDays: manualDays,
            primaryRegions: primaryRegions,
            calendar: calendar,
        ) { _, regions, _ in
            visited.formUnion(regions)
        }
        visited.remove(.other)
        return visited
    }

    private func forEachVisit(
        history: LocationHistoryProjection,
        manualDays: [DayPresence],
        primaryRegions: Set<Region>,
        calendar: Calendar,
        visit: (CalendarDay, Set<Region>, LocationSample?) -> Void,
    ) throws {
        try Task.checkCancellation()
        let authoritative = Dictionary(
            manualDays.filter(\.isAuthoritative).map { ($0.day, $0.regions) },
            uniquingKeysWith: { _, latest in latest },
        )
        var revisions: [UUID: SampleAttributionRevision] = [:]
        for revision in history.revisions {
            if let previous = revisions[revision.sampleID],
               !SampleAttributionRevision.newer(revision, than: previous)
            {
                continue
            }
            revisions[revision.sampleID] = revision
        }

        for entry in history.samples {
            try Task.checkCancellation()
            let day = CalendarDay(from: entry.sample.timestamp, in: calendar)
            var regions = entry.regions
            if let asserted = authoritative[day] {
                // Whole-day assertions win; GPS can illustrate only their exact regions.
                regions.formIntersection(asserted)
            } else if regions.contains(.other),
                      !(entry.sample.source.isGPS && revisions[entry.sample.id]?
                          .replacementRegions != nil)
            {
                let named = catalogRegion(at: entry.sample.coordinate)
                // Never turn enrichment into a new primary credit.
                if !primaryRegions.contains(named) {
                    regions.remove(.other)
                    regions.insert(named)
                }
            }
            visit(day, regions, entry.sample)
        }

        // Manual Other is an explicit unknown, even alongside named GPS visits.
        for day in manualDays {
            try Task.checkCancellation()
            visit(day.day, authoritative[day.day] ?? day.regions, nil)
        }
    }

    private func catalogRegion(at coordinate: Coordinate) -> Region {
        loadedCatalog().region(at: coordinate)
    }

    func catalogMatch(at coordinate: Coordinate) -> RegionBoundaryMatch? {
        loadedCatalog().matchWithBoundaryDistance(at: coordinate)
    }

    private func loadedCatalog() -> any RegionAttributing {
        if let catalog {
            return catalog
        }
        let loaded = Self.logger.measure(.loadCatalog, budget: .seconds(1)) {
            RegionAttributor(for: RegionCatalog.shared.all)
        }
        catalog = loaded
        return loaded
    }
}
