import Foundation
import RegionKit

public struct RegionArrival: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let region: Region
}

/// Only confirmed presentation state survives relaunch. A candidate never survives the loss
/// of its live recording authority. Neither the actor nor these preferences author region days.
struct RegionArrivalState: Codable, Sendable {
    let deviceID: RecordingDeviceID
    let generation: WhereDataGenerationID
    var lastStop: Region?
    var isTracked = false
    var latestArrival: RegionArrival?
    var stopSupport: Set<RegionStopSupport> = []
    var arrivalSupport: Set<RegionStopSupport> = []
    var dismissedCardID: UUID?
    var notifiedID: UUID?
    var requestsFirstCard = false
}

public actor RegionArrivals: WhereShutdownable {
    private let preferences: WherePreferences
    private let deviceID: RecordingDeviceID
    private var state: RegionArrivalState?
    private var evidence = RegionStopEvidence()
    private var trackedRegions: Set<Region>?
    private var retired = false
    private var liveCardID: UUID?
    private var cards: [UUID: AsyncStream<RegionArrival?>.Continuation] = [:]
    private var arrivals: [UUID: AsyncStream<RegionArrival>.Continuation] = [:]

    public private(set) var revision: UInt64 = 0

    init(preferences: WherePreferences, deviceID: RecordingDeviceID) {
        self.preferences = preferences
        self.deviceID = deviceID
    }

    public var isEnabled: Bool {
        !retired && state != nil && preferences.regionWelcomeScope != .none
    }

    public var pendingCard: RegionArrival? {
        guard isEnabled, let state, let arrival = state.latestArrival,
              state.dismissedCardID != arrival.id
        else { return nil }
        return arrival
    }

    /// A restored pending card must be rechecked against a fresh foreground location.
    /// A card confirmed by the current live recording scope can appear directly.
    public var latestLiveCardID: UUID? {
        pendingCard?.id == liveCardID ? liveCardID : nil
    }

    func activate(generation: WhereDataGenerationID) {
        guard !retired, state?.generation != generation else { return }
        resetEvidence()
        let saved = preferences.regionArrivalState
        if let saved, saved.deviceID == deviceID, saved.generation == generation {
            state = saved
        } else {
            var fresh = RegionArrivalState(deviceID: deviceID, generation: generation)
            if saved == nil, let legacy = preferences.locationWelcomeHistory {
                fresh.lastStop = legacy.lastRegion
                fresh.requestsFirstCard = legacy.lastRegion == nil
            }
            state = fresh
        }
        preferences.locationWelcomeHistory = nil
        if preferences.regionWelcomeScope == .none {
            clearHistory()
        } else {
            reconcileEligibility()
        }
        saveAndPublish()
    }

    func suspend() {
        guard state != nil else { return }
        resetEvidence()
        state = nil
        publishCard()
    }

    public func setScope(_ scope: RegionWelcomeScope) {
        guard !retired, scope != preferences.regionWelcomeScope else { return }
        preferences.regionWelcomeScope = scope
        resetEvidence()
        if scope == .none {
            clearHistory()
            if state == nil {
                // A user can change the picker with recording Off. Remove any preserved
                // baseline now so later re-enabling starts quietly.
                preferences.regionArrivalState = nil
                preferences.locationWelcomeHistory = nil
            }
        } else {
            reconcileEligibility()
        }
        saveAndPublish()
    }

    func setTrackedRegions(_ regions: Set<Region>) {
        guard !retired, regions != trackedRegions else { return }
        trackedRegions = regions
        resetEvidence()
        reconcileEligibility()
        saveAndPublish()
    }

    /// Only an ongoing system visit lacking an independent confirming fix requests acquisition.
    @discardableResult
    func observe(
        sample: LocationSample,
        region: Region?,
        isTracked: Bool,
        visit: RegionVisitPhase? = nil,
        generation: WhereDataGenerationID,
        now: Date,
        expectedRevision: UInt64? = nil,
    ) -> Bool {
        guard isEnabled, state?.generation == generation,
              expectedRevision.map({ $0 == revision }) ?? true,
              sample.source.isGPS, sample.recordingDeviceID == deviceID,
              sample.horizontalAccuracy.isFinite, sample.horizontalAccuracy >= 0,
              !Task.isCancelled
        else { return false }
        let named = region == .other ? nil : region
        switch evidence.observe(sample, region: named, visit: visit, now: now) {
            case .inconclusive: return false
            case .needsVisitFix: return true
            case let .stopped(support):
                if let named {
                    confirm(region: named, isTracked: isTracked, support: support)
                }
                return false
        }
    }

    public func updates() -> AsyncStream<RegionArrival?> {
        let (stream, continuation) = AsyncStream<RegionArrival?>
            .makeStream(bufferingPolicy: .bufferingNewest(1))
        guard !retired else {
            continuation.finish()
            return stream
        }
        let id = UUID()
        cards[id] = continuation
        continuation.yield(pendingCard)
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeCardSubscriber(id) }
        }
        return stream
    }

    /// Future eligible live transitions only. A subscription or explicit card reset never alerts.
    public func events() -> AsyncStream<RegionArrival> {
        let (stream, continuation) = AsyncStream<RegionArrival>.makeStream()
        guard !retired else {
            continuation.finish()
            return stream
        }
        let id = UUID()
        arrivals[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeArrivalSubscriber(id) }
        }
        return stream
    }

    public func dismissCard(id: UUID) {
        guard pendingCard?.id == id else { return }
        state?.dismissedCardID = id
        saveAndPublish()
    }

    func acknowledgeNotification(id: UUID) {
        guard state?.latestArrival?.id == id else { return }
        state?.notifiedID = id
        preferences.regionArrivalState = state
    }

    #if DEBUG
        public func resetCard() {
            guard !retired, preferences.regionWelcomeScope != .none else { return }
            resetEvidence()
            if state != nil {
                state?.requestsFirstCard = true
                state?.latestArrival = nil
                saveAndPublish()
            } else if var saved = preferences.regionArrivalState, saved.deviceID == deviceID {
                saved.requestsFirstCard = true
                saved.latestArrival = nil
                preferences.regionArrivalState = saved
            } else {
                preferences.locationWelcomeHistory = .init(lastRegion: nil)
            }
        }
    #endif

    public func shutdown() async {
        retired = true
        suspend()
        for subscriber in cards.values {
            subscriber.finish()
        }
        for subscriber in arrivals.values {
            subscriber.finish()
        }
        cards.removeAll()
        arrivals.removeAll()
    }

    private func confirm(region: Region, isTracked: Bool, support: Set<RegionStopSupport>) {
        guard var confirmed = state else { return }
        let previous = confirmed.lastStop
        let eligible = preferences.regionWelcomeScope == .all || isTracked
        let firstCard = eligible && confirmed.requestsFirstCard
        confirmed.stopSupport = support
        guard previous != region || firstCard else {
            state = confirmed
            preferences.regionArrivalState = confirmed
            return
        }
        confirmed.lastStop = region
        confirmed.isTracked = isTracked
        confirmed.latestArrival = nil
        confirmed.arrivalSupport = []
        confirmed.dismissedCardID = nil
        confirmed.notifiedID = nil
        if eligible, previous != nil || firstCard {
            confirmed.latestArrival = RegionArrival(id: UUID(), region: region)
            confirmed.arrivalSupport = support
            confirmed.requestsFirstCard = false
        }
        state = confirmed
        liveCardID = confirmed.latestArrival?.id
        saveAndPublish()
        if previous != nil, previous != region, let arrival = confirmed.latestArrival {
            for subscriber in arrivals.values {
                subscriber.yield(arrival)
            }
        }
    }

    private func clearHistory() {
        guard let state else { return }
        self.state = RegionArrivalState(deviceID: deviceID, generation: state.generation)
    }

    private func reconcileEligibility() {
        guard var current = state ?? preferences.regionArrivalState,
              current.deviceID == deviceID else { return }
        if let trackedRegions, let region = current.lastStop {
            current.isTracked = trackedRegions.contains(region)
        }
        if preferences.regionWelcomeScope == .tracked, !current.isTracked {
            current.latestArrival = nil
        }
        if state != nil {
            state = current
        } else {
            preferences.regionArrivalState = current
        }
    }

    private func resetEvidence() {
        revision += 1
        evidence = RegionStopEvidence()
        liveCardID = nil
    }

    private func saveAndPublish() {
        if let state {
            preferences.regionArrivalState = state
        }
        publishCard()
    }

    private func publishCard() {
        for subscriber in cards.values {
            subscriber.yield(pendingCard)
        }
    }

    private func removeCardSubscriber(_ id: UUID) {
        cards[id] = nil
    }

    private func removeArrivalSubscriber(_ id: UUID) {
        arrivals[id] = nil
    }
}

extension RegionArrivals {
    /// History changes can invalidate live evidence, but never synthesize a stop.
    func reconcileEvidence(using store: any WhereStore) async {
        var retriedConflict = false
        while !retired, !Task.isCancelled, let saved = state ?? preferences.regionArrivalState,
              saved.deviceID == deviceID
        {
            let captured = evidence.support.union(saved.stopSupport).union(saved.arrivalSupport)
            let admission = revision
            let invalid: Set<RegionStopSupport>?
            do {
                invalid = try await store.readSnapshot { [deviceID] in
                    guard try await store.dataGeneration().id == saved.generation
                    else { return nil }
                    guard !captured.isEmpty else { return [] }
                    let revisions = try await store
                        .sampleAttributionRevisions(for: Set(captured.map(\.id)))
                    let latest = Dictionary(revisions.map { ($0.sampleID, $0) }, uniquingKeysWith: {
                        SampleAttributionRevision.newer($0, than: $1) ? $0 : $1
                    })
                    let cutoff = try await store.recordingDeviceRemovals()
                        .filter { $0.deviceID == deviceID }.map(\.removedAt).min()
                    return captured.filter { reference in
                        if let cutoff, reference.time >= cutoff {
                            return true
                        }
                        return latest[reference.id]?.replacementRegions?
                            .contains(reference.region) == false
                    }
                }
            } catch is WhereStoreReadConflictError where !retriedConflict {
                retriedConflict = true
                continue
            } catch {
                // A failed read cannot validate the old evidence. A later live stop can seed
                // a new baseline without publishing a historical arrival.
                invalid = captured
            }
            guard !retired, !Task.isCancelled else { return }
            guard revision == admission else { continue }
            guard
                var current = state ?? preferences.regionArrivalState,
                current.generation == saved.generation, current.deviceID == deviceID
            else { return }
            guard let invalid else {
                suspend()
                preferences.regionArrivalState = nil
                return
            }
            let currentSupport = evidence.support.union(current.stopSupport)
                .union(current.arrivalSupport)
            if !invalid.isDisjoint(with: currentSupport) {
                revision += 1
                evidence.discard(invalid)
                if !invalid.isDisjoint(with: current.arrivalSupport) {
                    current.latestArrival = nil
                    current.arrivalSupport = []
                }
                if !invalid.isDisjoint(with: current.stopSupport) {
                    // A later reaffirmation may be corrected while the original stop
                    // remains sound. Its original evidence still establishes the baseline.
                    current.stopSupport = current.arrivalSupport
                    if current.stopSupport.isEmpty {
                        current.lastStop = nil
                    }
                }
                if state != nil {
                    state = current
                }
                preferences.regionArrivalState = current
                publishCard()
            }
            // An ordinary observation may have arrived during the read. Validate its IDs
            // against this change too without merging an earlier snapshot into newer evidence.
            if currentSupport.isSubset(of: captured) {
                return
            }
        }
    }
}
