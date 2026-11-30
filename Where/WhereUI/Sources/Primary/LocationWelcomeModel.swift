import Foundation
import Observation
import RegionKit
import WhereCore

/// App-wide acquisition and presentation state for the live-region welcome.
@MainActor
@Observable
public final class LocationWelcomeModel {
    public struct Presentation: Equatable {
        public let region: Region
    }

    enum ActionRequired: Equatable {
        case locationAccess
        case preciseLocation
    }

    enum State: Equatable {
        case idle
        case locating(showsProgress: Bool)
        case actionRequired(ActionRequired)
        case presenting(Presentation)
    }

    enum Accessory: Equatable {
        case locating
        case actionRequired(ActionRequired)
    }

    private enum ResolutionEvent {
        case delayElapsed
        case delayCancelled
        case resolved(CurrentRegionResolution)
    }

    private(set) var state: State = .idle

    var presentation: Presentation? {
        guard case let .presenting(presentation) = state else { return nil }
        return presentation
    }

    var accessory: Accessory? {
        switch state {
            case .locating(showsProgress: true): .locating
            case let .actionRequired(action): .actionRequired(action)
            case .idle, .locating(showsProgress: false), .presenting: nil
        }
    }

    private let arrivals: RegionArrivals
    private var presentedArrivalID: RegionArrival.ID?
    private let resolver: CurrentRegionResolver
    private let preferences: WherePreferences
    private let now: @Sendable () -> Date
    private let findingDelay: Duration
    private var resolutionSequence: UInt64 = 0

    init(
        services: WhereServices,
        preferences: WherePreferences,
        now: @escaping @Sendable () -> Date,
        findingDelay: Duration = .seconds(1),
    ) {
        arrivals = services.regionArrivals
        resolver = services.currentRegion
        self.preferences = preferences
        self.now = now
        self.findingDelay = findingDelay
    }

    /// Each active scene follows the same device-local scope, including edits made in another
    /// scene.
    func activate(scopeChanged: (RegionWelcomeScope) -> Void = { _ in }) async {
        let stream = await arrivals.updates()
        var observedScope: RegionWelcomeScope?
        var checkedRevision: UInt64?
        var checkedID: RegionArrival.ID?
        for await arrival in stream {
            guard !Task.isCancelled else { break }
            let scope = preferences.regionWelcomeScope
            if scope != observedScope {
                observedScope = scope
                scopeChanged(scope)
            }
            // The ingestor can suspend and reopen during foreground activation. Its revision
            // also distinguishes a reopen when the stream coalesces the intervening nil.
            let revision = await arrivals.revision
            if revision != checkedRevision {
                checkedRevision = revision
                checkedID = arrival?.id
                if scope != .none, await arrivals.isEnabled {
                    await resolve()
                } else {
                    clearPresentation()
                }
                continue
            }
            guard scope != .none else { continue }
            if let arrival {
                // Resuming authority republishes saved state. Only a new confirmed stop can
                // supersede this scene's foreground fix without another location request.
                guard arrival.id != checkedID,
                      await arrivals.latestLiveCardID == arrival.id,
                      !Task.isCancelled else { continue }
                present(arrival)
            } else if presentation != nil, await arrivals.pendingCard == nil, !Task.isCancelled {
                clearPresentation()
            }
        }
    }

    /// Performs one independent foreground lookup. A later lookup supersedes
    /// any earlier result that reaches the model out of order.
    func resolve() async {
        guard preferences.regionWelcomeScope != .none, !Task.isCancelled else { return }
        let (sequence, overflow) = resolutionSequence.addingReportingOverflow(1)
        precondition(!overflow, "Location welcome resolution sequence exhausted UInt64.")
        resolutionSequence = sequence
        presentedArrivalID = nil
        state = .locating(showsProgress: false)

        let resolution = await withTaskGroup(
            of: ResolutionEvent.self,
            returning: CurrentRegionResolution.self,
        ) { group in
            let resolver = resolver
            let now = now
            group.addTask {
                await .resolved(resolver.resolve(now: now()))
            }
            group.addTask { [findingDelay] in
                do {
                    try await Task.sleep(for: findingDelay)
                    return .delayElapsed
                } catch {
                    return .delayCancelled
                }
            }

            for await event in group {
                switch event {
                    case .delayElapsed:
                        guard
                            !Task.isCancelled,
                            sequence == resolutionSequence,
                            state == .locating(showsProgress: false)
                        else { continue }
                        state = .locating(showsProgress: true)
                    case .delayCancelled:
                        continue
                    case let .resolved(resolution):
                        group.cancelAll()
                        return resolution
                }
            }
            return .unavailable(.location(.cancellation))
        }

        let pending = await arrivals.pendingCard
        guard
            !Task.isCancelled,
            preferences.regionWelcomeScope != .none,
            sequence == resolutionSequence
        else {
            if sequence == resolutionSequence {
                state = .idle
            }
            return
        }

        switch resolution {
            case let .resolved(region):
                if let pending, pending.region == region {
                    present(pending)
                } else {
                    state = .idle
                }
            case let .unavailable(reason):
                state = actionRequired(for: reason).map(State.actionRequired) ?? .idle
        }
    }

    private func present(_ arrival: RegionArrival) {
        presentedArrivalID = arrival.id
        state = .presenting(Presentation(region: arrival.region))
    }

    private func clearPresentation() {
        presentedArrivalID = nil
        state = .idle
    }

    func dismiss() {
        if let id = presentedArrivalID {
            Task { await arrivals.dismissCard(id: id) }
        }
        clearPresentation()
    }

    func deactivate() {
        let (sequence, overflow) = resolutionSequence.addingReportingOverflow(1)
        precondition(!overflow, "Location welcome resolution sequence exhausted UInt64.")
        resolutionSequence = sequence
        clearPresentation()
    }

    private func actionRequired(
        for reason: CurrentRegionResolution.UnavailableReason,
    ) -> ActionRequired? {
        guard case let .location(locationReason) = reason else { return nil }
        switch locationReason {
            case .preciseLocationDisabled:
                return .preciseLocation
            case let .authorizationUnavailable(status):
                switch status {
                    case .denied, .restricted: return .locationAccess
                    case .always, .whenInUse, .notDetermined: return nil
                }
            case .timeout, .providerFailure, .cancellation:
                return nil
        }
    }

    #if DEBUG
        /// Seeds a deterministic presentation for previews and image snapshots.
        @_spi(Testing) public func presentForTesting(
            region: Region,
        ) {
            state = .presenting(Presentation(region: region))
        }

        /// Seeds the delayed locating accessory without running Core Location.
        @_spi(Testing) public func showLocatingForTesting() {
            state = .locating(showsProgress: true)
        }

        /// Seeds an actionable location-access failure without Core Location.
        @_spi(Testing) public func showLocationAccessActionForTesting() {
            state = .actionRequired(.locationAccess)
        }

        /// Seeds an actionable Precise Location failure without Core Location.
        @_spi(Testing) public func showPreciseLocationActionForTesting() {
            state = .actionRequired(.preciseLocation)
        }
    #endif
}
