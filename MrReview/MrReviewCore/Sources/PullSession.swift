import Foundation
import MrReviewAPI

extension ReviewSession {
    func refreshPullSources(_ grant: Grant, epoch: UUID) async throws {
        let read = UUID()
        sourceRead = read
        let bytes = try await grant.transport.pull(.sources)
        guard sourceRead == read else { return }
        guard generation == epoch else { throw ReviewClientError.superseded }
        let sources = try JSONDecoder().decode([PullRepository].self, from: bytes)
        // Hide retired sources immediately, even if persisting the purge fails.
        let current = Set(sources.map(\.registration))
        let lost = !(pullRegistrations ?? []).isSubset(of: current)
        pullRegistrations = pullRegistrations?.intersection(current)
        if lost {
            try await restrictInbox(grant, epoch: epoch)
        }
        try await store.savePullSources(sources, scope: grant.scope)
        guard generation == epoch else { throw ReviewClientError.superseded }
        guard sourceRead == read else { return }
        pullRegistrations = current
        pullRefresh = UUID()
        let data = try await grant.transport.pull(.ruleVersion)
        guard generation == epoch, sourceRead == read else { return }
        ruleRefresh = try JSONDecoder().decode(UUID.self, from: data)
    }

    private func deny(_ registration: UUID?, grant: Grant, epoch: UUID) async throws {
        guard generation == epoch else { throw ReviewClientError.superseded }
        // Invalidate inventory reads started before the denial. The service
        // assigns a fresh registration when the owner restores the account.
        sourceRead = UUID()
        if let registration {
            pullRegistrations?.remove(registration)
        } else {
            pullRegistrations = []
        }
        try await restrictInbox(grant, epoch: epoch)
        try await store.removePullSource(registration, scope: grant.scope)
    }

    func pullBytes(_ query: PullQuery, registration: UUID?) async throws -> Data {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        do {
            let data = try await grant.transport.pull(query)
            try Task.checkCancellation()
            guard generation == epoch,
                  registration.map({ pullRegistrations?.contains($0) == true }) ?? true
            else {
                throw ReviewClientError.superseded
            }
            return data
        } catch {
            if (error as? ReviewClientError) == .server(403) {
                // A standalone plan can lose access independently of every GitHub repository.
                if case .inbox = query {
                    throw error
                }
                if case .verifyAlert = query {
                    throw error
                }
                if case .progress = query, registration == nil {
                    throw error
                }
                try await deny(registration, grant: grant, epoch: epoch)
            }
            if generation == epoch,
               (error as? ReviewClientError) == .rejected
            {
                await handle(error)
            }
            throw error
        }
    }

    func validPull(_ source: UUID, epoch: UUID) throws {
        try Task.checkCancellation()
        guard generation == epoch,
              pullRegistrations?.contains(source) == true
        else { throw ReviewClientError.superseded }
    }

    func offline(_ error: any Error) -> Bool {
        guard let error = error as? URLError else { return false }
        return [
            .notConnectedToInternet,
            .networkConnectionLost,
            .timedOut,
            .cannotFindHost,
            .cannotConnectToHost,
            .dnsLookupFailed,
        ].contains(error.code)
    }

    public func pullListings() async throws -> [PullListing] {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        var result = [PullListing]()
        do {
            let data = try await pullBytes(.listings, registration: nil)
            let rows = try JSONDecoder().decode([PullListing].self, from: data)
            for row in rows {
                let registration = row.repository.registration
                if row.denied {
                    try await deny(registration, grant: grant, epoch: epoch)
                    result.append(row)
                    continue
                }
                try validPull(registration, epoch: epoch)
                if row.issue == nil {
                    try await store.savePull(
                        JSONEncoder().encode(row),
                        key: .listing,
                        scope: grant.scope,
                        registration: registration,
                    )
                    result.append(row)
                } else {
                    result.append(row)
                }
            }
        } catch {
            guard offline(error) else { throw error }
            for source in try await store.pullSources(scope: grant.scope) {
                guard let cached = try await store.savedPull(
                    .listing,
                    scope: grant.scope,
                    registration: source.registration,
                ) else {
                    result.append(PullListing(
                        repository: source,
                        pulls: [],
                        issue: "Offline. No saved list.",
                    ))
                    continue
                }
                let old = try JSONDecoder().decode(PullListing.self, from: cached.bytes)
                result.append(PullListing(
                    repository: source,
                    pulls: old.pulls,
                    issue: "Offline. Saved \(cached.saved.formatted()).",
                ))
            }
        }
        guard generation == epoch else { throw ReviewClientError.superseded }
        return result
            .filter { $0.denied || pullRegistrations?.contains($0.repository.registration) == true }
    }

    public func validate(_ association: PullAssociation, reviewID: String) async throws {
        let bytes = try await pullBytes(
            .validate(association, reviewID: reviewID),
            registration: association.registration,
        )
        guard try JSONDecoder().decode(Bool.self, from: bytes)
        else { throw ReviewClientError.changed }
    }

    public func pullReview(_ id: PullID) async throws -> PullReview {
        try await openPull(.open(id), id: id, registration: nil)
    }

    public func pullReview(_ destination: PullDestination) async throws -> PullReview {
        let value = try await openPull(
            .pinned(destination),
            id: destination.id,
            registration: destination.registration,
        )
        guard value.diff.id == destination.comparison else { throw ReviewClientError.changed }
        return value
    }

    private func openPull(
        _ query: PullQuery,
        id: PullID,
        registration: UUID?,
    ) async throws -> PullReview {
        if pullRegistrations == nil {
            await refresh()
        }
        let epoch = generation
        guard let grant else { throw ReviewClientError.unavailable }
        let data: Data
        do { data = try await pullBytes(query, registration: registration) }
        catch {
            guard offline(error),
                  let source = try await store.pullSources(scope: grant.scope)
                      .first(where: { $0.name.lowercased() == id.repository.lowercased() }),
                  registration == nil || source.registration == registration else { throw error }
            let key: PullCacheKey
            if case let .pinned(target) = query {
                key = .comparison(target.comparison)
            } else {
                guard let pointer = try await store.savedPull(
                    .latest(id.number),
                    scope: grant.scope,
                    registration: source.registration,
                ) else { throw error }
                key = .comparison(String(decoding: pointer.bytes, as: UTF8.self))
            }
            guard let cached = try await store.savedPull(
                key,
                scope: grant.scope,
                registration: source.registration,
            ) else { throw error }
            try validPull(source.registration, epoch: epoch)
            let old = try JSONDecoder().decode(PullReview.self, from: cached.bytes)
            guard old.metadata.summary.id.number == id.number,
                  old.repository == source else { throw ReviewClientError.changed }
            let metadata = PullMetadata(
                summary: old.metadata.summary,
                body: old.metadata.body,
                stack: old.metadata.stack,
                issue: "Offline. Saved \(cached.saved.formatted()). Reconnect to verify plan associations.",
            )
            return PullReview(
                repository: source,
                metadata: metadata,
                diff: old.diff,
                focus: old.focus,
                plans: [],
            )
        }
        let start = try JSONDecoder().decode(PullReviewStart.self, from: data)
        let source = start.repository.registration
        guard start.metadata.summary.id.number == id.number,
              start.metadata.summary.id.repository.lowercased() == id.repository.lowercased(),
              start.repository.name.lowercased() == id.repository.lowercased(),
              pullRegistrations?.contains(source) == true,
              registration == nil || source == registration
        else { throw ReviewClientError.superseded }
        if case let .pinned(target) = query, target.comparison != start.page.request.comparison {
            throw ReviewClientError.changed
        }
        var inventory = try PullInventory(start)
        while let next = inventory.next {
            let page = try await pullBytes(.files(next), registration: source)
            guard generation == epoch else { throw ReviewClientError.superseded }
            try inventory.append(JSONDecoder().decode(PullFilePage.self, from: page))
        }
        let review = try inventory.review()
        try validPull(source, epoch: epoch)
        try await store.savePull(
            JSONEncoder().encode(review),
            key: .comparison(review.diff.id),
            scope: grant.scope,
            registration: source,
        )
        if case .open = query {
            try await store.savePull(
                Data(review.diff.id.utf8),
                key: .latest(id.number),
                scope: grant.scope,
                registration: source,
            )
        }
        try validPull(source, epoch: epoch)
        return review
    }

    private func pinnedBytes(
        _ query: PullQuery,
        registration: UUID,
        key: PullCacheKey,
    ) async throws -> Data {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try validPull(registration, epoch: epoch)
        let bytes: Data
        do {
            let fresh = try await pullBytes(query, registration: registration)
            try await store.savePull(
                fresh,
                key: key,
                scope: grant.scope,
                registration: registration,
            )
            bytes = fresh
        } catch {
            guard offline(error), let saved = try await store.savedPull(
                key,
                scope: grant.scope,
                registration: registration,
            ) else { throw error }
            bytes = saved.bytes
        }
        try validPull(registration, epoch: epoch)
        return bytes
    }

    public func pullPatch(
        _ review: PullReview,
        fileID: String,
        context: Int = 3,
    ) async throws -> PullPatch {
        let read = review.target(fileID)
        let data = try await pinnedBytes(
            .patch(read, context: context),
            registration: read.registration,
            key: .patch(read.comparison, fileID, context),
        )
        let patch = try JSONDecoder().decode(PullPatch.self, from: data)
        guard patch.file.id == fileID else { throw ReviewClientError.invalidResponse }
        return patch
    }

    public func pullImage(
        _ review: PullReview,
        fileID: String,
        side: PullSide,
    ) async throws -> Data {
        let read = review.target(fileID)
        return try await pinnedBytes(
            .image(read, side: side),
            registration: read.registration,
            key: .image(read.comparison, fileID, side),
        )
    }
}

extension PullReview {
    func target(_ fileID: String) -> PullRead {
        PullRead(
            id: metadata.summary.id,
            registration: repository.registration,
            comparison: diff.id,
            fileID: fileID,
        )
    }
}
