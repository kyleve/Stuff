import Foundation
import PeriscopeCore
import RegionKit

public struct RegionArrival: Identifiable, Codable, Equatable, Sendable {
    /// One confirmed arrival. Its single-value encoding preserves the UUID already stored in
    /// pending cards and in both channel acknowledgements.
    public struct ID: RawRepresentable, Codable, Hashable, Sendable {
        public let rawValue: UUID

        public init(rawValue: UUID) {
            self.rawValue = rawValue
        }

        public init(from decoder: any Decoder) throws {
            rawValue = try decoder.singleValueContainer().decode(UUID.self)
        }

        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(rawValue)
        }
    }

    public let id: ID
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
    var dismissedCardID: RegionArrival.ID?
    var notifiedID: RegionArrival.ID?
    var requestsFirstCard = false

    /// Returns true when card subscribers need the updated stop. A repeated stop refreshes its
    /// correction evidence and preserves its original arrival and acknowledgements.
    mutating func confirmStop(
        in region: Region,
        isTracked: Bool,
        eligible: Bool,
        support: Set<RegionStopSupport>,
    ) -> Bool {
        stopSupport = support
        let firstCard = eligible && requestsFirstCard
        guard lastStop != region || firstCard else { return false }

        let hadPreviousStop = lastStop != nil
        lastStop = region
        self.isTracked = isTracked
        dismissedCardID = nil
        notifiedID = nil
        if eligible, hadPreviousStop || firstCard {
            latestArrival = RegionArrival(id: .init(rawValue: UUID()), region: region)
            arrivalSupport = support
            requestsFirstCard = false
        } else {
            latestArrival = nil
            arrivalSupport = []
        }
        return true
    }
}

public actor RegionArrivals: WhereShutdownable {
    private struct CardSubscriberID: Hashable, Sendable {
        let rawValue = UUID()
    }

    private let preferences: WherePreferences
    private let deviceID: RecordingDeviceID
    private let scheduler: any RegionArrivalNotificationScheduling
    private let activity: RegionArrivalNotificationActivity
    private static let logger = WhereLog.reminders(RegionArrivalNotificationLog.self)
    private var state: RegionArrivalState?
    private var evidence = RegionStopEvidence()
    private var trackedRegions: Set<Region>?
    private var retired = false
    private var liveCardID: RegionArrival.ID?
    private var cards: [CardSubscriberID: AsyncStream<RegionArrival?>.Continuation] = [:]

    public private(set) var revision: UInt64 = 0

    init(
        preferences: WherePreferences,
        deviceID: RecordingDeviceID,
        scheduler: any RegionArrivalNotificationScheduling,
        activity: RegionArrivalNotificationActivity,
    ) {
        self.preferences = preferences
        self.deviceID = deviceID
        self.scheduler = scheduler
        self.activity = activity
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
    public var latestLiveCardID: RegionArrival.ID? {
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

    /// WhereServices loads tracked regions from the journal and refreshes this in-memory set
    /// after changes. Only the resulting welcome state is saved in device preferences.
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
        isCommittedObservation: Bool = true,
    ) async -> Bool {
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
                // Snapshot intent and activity before publishing the stop to card subscribers.
                let optInID = preferences.arrivalNotificationOptInID
                let period = activity.deliveryPeriod
                if let named, let arrival = confirm(
                       region: named,
                       isTracked: isTracked,
                       support: support,
                   ),
                   isCommittedObservation, let optInID, let period
                {
                    await submitNotification(
                        for: arrival,
                        optInID: optInID,
                        backgroundPeriod: period,
                        admission: revision,
                    )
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
        let id = CardSubscriberID()
        cards[id] = continuation
        continuation.yield(pendingCard)
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeCardSubscriber(id) }
        }
        return stream
    }

    public func dismissCard(id: RegionArrival.ID) {
        guard pendingCard?.id == id else { return }
        state?.dismissedCardID = id
        saveAndPublish()
    }

    private func submitNotification(
        for arrival: RegionArrival,
        optInID: WherePreferences.ArrivalNotificationOptInID,
        backgroundPeriod: UInt64,
        admission: UInt64,
    ) async {
        guard await scheduler.isAuthorized(),
              !Task.isCancelled, revision == admission,
              activity.deliveryPeriod == backgroundPeriod,
              isEnabled, preferences.arrivalNotificationOptInID == optInID,
              state?.latestArrival?.id == arrival.id, state?.notifiedID != arrival.id
        else { return }

        // Claim before crossing into iOS. A failed or interrupted submission remains claimed;
        // the independent pending card survives. Relaunch never resubmits a previous stop.
        state?.notifiedID = arrival.id
        preferences.regionArrivalState = state
        do {
            try await scheduler.postWelcome(arrival)
        } catch {
            Self.logger.submissionFailed()
        }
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
        cards.removeAll()
    }

    private func confirm(
        region: Region,
        isTracked: Bool,
        support: Set<RegionStopSupport>,
    ) -> RegionArrival? {
        let previous = state?.lastStop
        guard let shouldPublish = state?.confirmStop(
            in: region,
            isTracked: isTracked,
            eligible: preferences.regionWelcomeScope == .all || isTracked,
            support: support,
        ) else { return nil }
        // Mutation, persistence and publication finish in the same actor turn.
        preferences.regionArrivalState = state
        guard shouldPublish else { return nil }
        liveCardID = state?.latestArrival?.id
        publishCard()
        guard let previous, previous != region else { return nil }
        return state?.latestArrival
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

    private func removeCardSubscriber(_ id: CardSubscriberID) {
        cards[id] = nil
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
