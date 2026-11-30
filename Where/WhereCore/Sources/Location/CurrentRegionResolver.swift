import Foundation
import RegionKit

/// Resolves the device's current named region while automatic recording is authorized.
public struct CurrentRegionResolver: Sendable {
    static let maximumFixAge: TimeInterval = 60
    private static let maximumHorizontalAccuracy = 1000.0
    private static let logger = WhereLog.location(CurrentRegionResolverLog.self)

    private let ingestor: LocationIngestor
    init(ingestor: LocationIngestor) {
        self.ingestor = ingestor
    }

    public func resolve(now: Date) async -> CurrentRegionResolution {
        await Self.logger.measure(.resolve, budget: .seconds(10)) {
            let lookup = await ingestor.resolveWelcome(now: now)
            return finish(lookup.resolution, sample: lookup.sample, now: now)
        }
    }

    struct Identification: Sendable {
        let resolution: CurrentRegionResolution
        let isTracked: Bool

        static func unavailable(_ reason: CurrentRegionResolution.UnavailableReason) -> Self {
            Self(resolution: .unavailable(reason), isTracked: false)
        }
    }

    /// One tracked match supplies both boundary confidence and membership, even if the
    /// tracked selection changes during a subsequent catalog lookup.
    static func identify(
        _ sample: LocationSample,
        now: Date,
        tracked: any RegionAttributing,
        elsewhere: ElsewhereResolver,
    ) async -> Identification {
        guard sample.horizontalAccuracy >= 0 else { return .unavailable(.invalidFix) }
        guard abs(now.timeIntervalSince(sample.timestamp)) <= maximumFixAge else {
            return .unavailable(.staleFix)
        }
        guard sample.horizontalAccuracy <= maximumHorizontalAccuracy else {
            return .unavailable(.excessiveUncertainty)
        }

        let trackedMatch = tracked.matchWithBoundaryDistance(at: sample.coordinate)
        let match: RegionBoundaryMatch? = if let trackedMatch {
            trackedMatch
        } else {
            await elsewhere.catalogMatch(at: sample.coordinate)
        }
        guard let match else { return .unavailable(.outsideTrackedRegions) }
        guard sample.horizontalAccuracy < match.boundaryDistance else {
            return .unavailable(.boundaryUncertainty)
        }
        return Identification(resolution: .resolved(match.region), isTracked: trackedMatch != nil)
    }

    private func finish(
        _ resolution: CurrentRegionResolution,
        sample: LocationSample?,
        now: Date,
    ) -> CurrentRegionResolution {
        Self.logger.finished(
            reason: .shared(.category, reasonCode(for: resolution)),
            ageBucket: .shared(.category, ageBucket(for: sample, now: now)),
            accuracyBucket: .shared(.category, accuracyBucket(for: sample)),
        )
        return resolution
    }

    private func reasonCode(
        for resolution: CurrentRegionResolution,
    ) -> CurrentRegionResolverLog.Reason {
        switch resolution {
            case .resolved: .resolved
            case let .unavailable(reason):
                switch reason {
                    case .recordingInactive: .recordingInactive
                    case .invalidFix: .invalidFix
                    case .staleFix: .staleFix
                    case .excessiveUncertainty: .excessiveUncertainty
                    case .boundaryUncertainty: .boundaryUncertainty
                    case .outsideTrackedRegions: .outsideTrackedRegions
                    case let .location(reason):
                        switch reason {
                            case .authorizationUnavailable: .authorizationUnavailable
                            case .preciseLocationDisabled: .preciseLocationDisabled
                            case .timeout: .timeout
                            case .providerFailure: .providerFailure
                            case .cancellation: .cancellation
                        }
                }
        }
    }

    private func ageBucket(
        for sample: LocationSample?,
        now: Date,
    ) -> CurrentRegionResolverLog.AgeBucket {
        guard let sample else { return .unavailable }
        let age = abs(now.timeIntervalSince(sample.timestamp))
        if age <= 10 {
            return .fresh
        }
        if age <= 60 {
            return .recent
        }
        return .stale
    }

    private func accuracyBucket(
        for sample: LocationSample?,
    ) -> CurrentRegionResolverLog.AccuracyBucket {
        guard let sample else { return .unavailable }
        if sample.horizontalAccuracy < 0 {
            return .invalid
        }
        if sample.horizontalAccuracy <= 100 {
            return .precise
        }
        if sample.horizontalAccuracy <= 1000 {
            return .kilometer
        }
        return .excessive
    }
}

/// The welcome collaborators owned by the recording scope.
struct WelcomeTracking: Sendable {
    let arrivals: RegionArrivals
    let tracked: any RegionAttributing
    let elsewhere: ElsewhereResolver
    let now: @Sendable () -> Date
}
