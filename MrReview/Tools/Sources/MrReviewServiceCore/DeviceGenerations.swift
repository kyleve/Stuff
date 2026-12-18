import Foundation
import MrReviewAPI

struct StaleGeneration: Error {}

extension DeviceObservation {
    init(app: String?, platform: String?) {
        let printable = app.flatMap { value in
            (1 ... 128).contains(value.utf8.count) &&
                value.utf8.allSatisfy { (32 ... 126).contains($0) } ? value : nil
        }
        self.init(
            api: ReviewBuild.id,
            appBuild: printable,
            platform: platform == "mac" || platform == "ios" ? platform : nil,
            lastSeen: Date(),
        )
    }

    func supersedes(_ old: Self?) -> Bool {
        guard let old else { return true }
        // Avoid rewriting the registration on every patch in a large diff.
        return old.api != api || old.appBuild != appBuild || old.platform != platform ||
            abs(lastSeen.timeIntervalSince(old.lastSeen)) >= 60
    }
}

extension DeviceGrant {
    /// A lost acknowledgement may retry the exact last transition. Remember
    /// retired IDs too so a replacement cannot bring an old queue back to life.
    mutating func negotiate(_ request: ReviewGenerationRequest) throws {
        guard let replacement = request.replacement else {
            guard device == request.device else { throw StaleGeneration() }
            return
        }
        if replacement == device, previous == request.device {
            return
        }
        guard request.device == device, replacement != device, !retired.contains(replacement)
        else { throw StaleGeneration() }
        retired.insert(device)
        previous = device
        device = replacement
    }
}

extension Library {
    func negotiate(
        token: String,
        request: ReviewGenerationRequest,
        observation: DeviceObservation,
    ) throws -> ReviewGeneration {
        let grant = try authorize(token)
        guard let index = state.grants.firstIndex(where: { $0.id == grant.id })
        else { throw Access.unauthorized }
        var next = state
        try next.grants[index].negotiate(request)
        let replacement = next.grants[index].device
        if replacement != grant.device {
            // Never supersede a request between checking its authority and
            // dispatching an external effect. A busy device can retry unchanged.
            // Ask now can outlive its HTTP response. Its provider may have
            // checked permission and suspended just before sending content.
            guard activeRequests[grant.id] == nil, runningAnswer?.grantID != grant.id,
                  !codeTasks.values.contains(where: { $0.grantID == grant.id })
            else { throw Access.unavailable }
            next.pauseAnswers(for: grant.id)
        }
        if observation.supersedes(grant.observation) {
            next.grants[index].observation = observation
        }
        if replacement != grant.device {
            try publish(next, inventory: summaries)
            closeSubscriptions(grantID: grant.id)
            scheduleAnswer()
        } else {
            try store.save(next)
        }
        return ReviewGeneration(service: store.service, device: replacement)
    }

    @discardableResult
    func authorize(_ token: String, generation: ReviewGeneration?) throws -> DeviceGrant {
        let grant = try authorize(token)
        guard generation?.service == store.service, generation?.device == grant.device
        else { throw StaleGeneration() }
        return grant
    }

    /// Body streaming can outlive a reset. Admit only a fully received request,
    /// keep its generation current across suspensions and check revocation again
    /// before returning its result. Different paired devices remain independent.
    func dispatch(
        token: String,
        generation: ReviewGeneration?,
        observation: DeviceObservation,
        operation: @Sendable () async throws -> ReadResponse,
    ) async throws -> ReadResponse {
        let grant = try authorize(token, generation: generation)
        if observation.supersedes(grant.observation),
           let index = state.grants.firstIndex(where: { $0.id == grant.id })
        {
            var next = state
            next.grants[index].observation = observation
            try store.save(next)
        }
        activeRequests[grant.id, default: 0] += 1
        defer {
            if activeRequests[grant.id] == 1 {
                activeRequests[grant.id] = nil
            } else {
                activeRequests[grant.id, default: 0] -= 1
            }
        }
        let result = try await operation()
        try authorize(token, generation: generation)
        return result
    }
}
