import Foundation
import MrReviewAPI

extension ReviewSession.Connection {
    public var isOffline: Bool {
        switch self {
            case .unpaired, .checking, .current: false
            case let .interrupted(error): ReviewSession.isOffline(error)
        }
    }
}

public struct SavedPullReview: Sendable {
    public let review: PullReview
    public let saved: Date
}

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
        let changed = pullRegistrations != current
        let lost = !(pullRegistrations ?? []).isSubset(of: current)
        pullRegistrations = pullRegistrations?.intersection(current)
        if lost {
            try await restrictInbox(grant, epoch: epoch)
        }
        guard generation == epoch, sourceRead == read else { return }
        try await store.savePullSources(sources, scope: grant.scope)
        guard generation == epoch else { throw ReviewClientError.superseded }
        guard sourceRead == read else { return }
        pullRegistrations = current
        if changed {
            pullRefresh = UUID()
        }
        let data = try await grant.transport.pull(.ruleVersion)
        guard generation == epoch, sourceRead == read else { return }
        ruleRefresh = try JSONDecoder().decode(UUID.self, from: data)
    }

    private func deny(_ registration: UUID, grant: Grant, epoch: UUID) async throws {
        guard generation == epoch else { throw ReviewClientError.superseded }
        // Invalidate inventory reads started before the denial. The service
        // assigns a fresh registration when the owner restores the account.
        guard pullRegistrations?.remove(registration) != nil else { return }
        sourceRead = UUID()
        pullRefresh = UUID()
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
            // A 403 only identifies the registration that made the request.
            // Refused Home actions (including opened receipts) remain retryable.
            if (error as? ReviewClientError) == .server(403), let registration {
                switch query {
                    case .inbox, .verifyAlert, .sources, .listings, .ruleVersion: break
                    case .validate, .code, .progress, .setProtocolViewer, .viewers, .viewer, .rules,
                         .override, .preview, .open, .openCurrent, .pinned, .files, .patch, .syntax,
                         .image, .document, .documentAsset:
                        try await deny(registration, grant: grant, epoch: epoch)
                }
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
        Self.isOffline(error)
    }

    /// Only transport failures permit offline fallback. A server refusal or a
    /// certificate failure needs its own recovery, even with cached content.
    public nonisolated static func isOffline(_ error: any Error) -> Bool {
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
        let epoch = generation
        let refresh = pullRefresh
        let rows = try await listingReads
            .value(refresh) { try await self.readListings(refresh: refresh) }
        try Task.checkCancellation()
        guard generation == epoch,
              refresh == pullRefresh else { throw ReviewClientError.superseded }
        let visible = rows.filter { !$0.denied }
        if savedListings != visible {
            savedListings = visible
        }
        return rows
    }

    private func readListings(refresh: UUID) async throws -> [PullListing] {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let read = await store.beginPullRead()
        defer { Task { await store.finishPullRead(read) } }
        guard generation == epoch,
              refresh == pullRefresh else { throw ReviewClientError.superseded }
        // The session already holds the last authorized rows, including at
        // launch. Leave them in place if this read fails so the UI can handle
        // the transport error once, separately from actual repository issues.
        let data = try await pullBytes(.listings, registration: nil)
        let rows = try JSONDecoder().decode([PullListing].self, from: data)
        for row in rows {
            try Task.checkCancellation()
            let registration = row.repository.registration
            if row.denied {
                try await deny(registration, grant: grant, epoch: epoch)
                continue
            }
            try validPull(registration, epoch: epoch)
            guard refresh == pullRefresh else { throw ReviewClientError.superseded }
            if row.issue == nil {
                try await store.savePull(
                    JSONEncoder().encode(row),
                    key: .listing,
                    scope: grant.scope,
                    registration: registration,
                    read: read,
                )
            }
        }
        guard generation == epoch else { throw ReviewClientError.superseded }
        return rows.filter {
            $0.denied || pullRegistrations?.contains($0.repository.registration) == true
        }
    }

    public func validate(_ association: PullAssociation, reviewID: String) async throws {
        let bytes = try await pullBytes(
            .validate(association, reviewID: reviewID),
            registration: association.registration,
        )
        guard try JSONDecoder().decode(Bool.self, from: bytes)
        else { throw ReviewClientError.changed }
    }

    /// A saved comparison can be read before a service round trip. Plan
    /// associations can change independently and require a fresh lookup.
    public func savedPullReview(
        _ id: PullID,
        pinned: PullDestination?,
    ) async throws -> SavedPullReview? {
        guard let grant else { return nil }
        let epoch = generation
        guard let source = try await store.pullSources(scope: grant.scope)
            .first(where: { $0.name.lowercased() == id.repository.lowercased() })
        else { return nil }
        let comparison: String
        if let pinned {
            guard pinned.id == id, pinned.registration == source.registration else { return nil }
            comparison = pinned.comparison
        } else {
            guard let pointer = try await store.savedPull(
                .latest(id.number),
                scope: grant.scope,
                registration: source.registration,
            ) else { return nil }
            comparison = String(decoding: pointer.bytes, as: UTF8.self)
        }
        guard let cached = try await store.savedPull(
            .comparison(comparison),
            scope: grant.scope,
            registration: source.registration,
        ) else { return nil }
        try validPull(source.registration, epoch: epoch)
        let old = try JSONDecoder().decode(PullReview.self, from: cached.bytes)
        guard old.metadata.summary.id.number == id.number,
              old.metadata.summary.id.repository.lowercased() == id.repository.lowercased(),
              old.repository == source, old.diff.id == comparison else { return nil }
        let review = PullReview(
            repository: source,
            metadata: old.metadata,
            diff: old.diff,
            focus: old.focus,
            plans: [],
            archives: old.archives,
        )
        return SavedPullReview(review: review, saved: cached.saved)
    }

    /// A general PR link needs a fresh identity before reusing a window. The
    /// first page carries the same immutable comparison as the full inventory.
    public func currentComparison(_ id: PullID) async throws -> PullDestination {
        let start = try await firstPage(id, pinned: nil, fresh: true)
        _ = try PullInventory(start)
        return PullDestination(
            id: start.metadata.summary.id,
            registration: start.repository.registration,
            comparison: start.page.request.comparison,
            fileID: nil,
            side: nil,
            lines: nil,
        )
    }

    private func firstPage(
        _ id: PullID,
        pinned: PullDestination?,
        fresh: Bool,
    ) async throws -> PullReviewStart {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        // A pasted link can pair one repository's name with another's UUID.
        // Only a matching local registration can be retired by a 403. Capture it
        // before sending so a late denial cannot evict a replacement.
        let registration = try await store.pullSources(scope: grant.scope)
            .first { $0.name.lowercased() == id.repository.lowercased() }?.registration
        guard generation == epoch else { throw ReviewClientError.superseded }
        if let pinned {
            guard pinned.id == id, pinned.registration == registration
            else { throw ReviewClientError.changed }
        }
        let query: PullQuery = pinned
            .map(PullQuery.pinned) ?? (fresh ? .openCurrent(id) : .open(id))
        let data = try await pullBytes(query, registration: registration)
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
        return start
    }

    public func pullReview(
        _ id: PullID,
        pinned: PullDestination? = nil,
        fresh: Bool = false,
        preview: (PullReviewStart) -> Void = { _ in },
    ) async throws -> PullReview {
        if pullRegistrations == nil {
            await refresh()
        }
        let epoch = generation
        guard let grant else { throw ReviewClientError.unavailable }
        let read = await store.beginPullRead()
        defer { Task { await store.finishPullRead(read) } }
        guard generation == epoch else { throw ReviewClientError.superseded }
        let start = try await firstPage(id, pinned: pinned, fresh: fresh)
        let source = start.repository.registration
        var inventory = try PullInventory(start)
        if inventory.next != nil {
            preview(start)
        }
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
            read: read,
        )
        if pinned == nil {
            try validPull(source, epoch: epoch)
            try await store.savePull(
                Data(review.diff.id.utf8),
                key: .latest(id.number),
                scope: grant.scope,
                registration: source,
                read: read,
            )
        }
        try validPull(source, epoch: epoch)
        return review
    }

    private func payload(
        _ query: PullQuery,
        registration: UUID,
        key: PullCacheKey,
    ) async throws -> PullPayload {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try validPull(registration, epoch: epoch)
        let value = try await fileReads.value(PullRowKey(
            scope: grant.scope,
            registration: registration,
            key: key,
        )) {
            if let saved = try await self.store.savedPull(
                key,
                scope: grant.scope,
                registration: registration,
            ), let value = try? await PullPayload.decode(saved.bytes, for: query), value.reusable {
                return value
            }
            try self.validPull(registration, epoch: epoch)
            let fresh = try await self.pullBytes(query, registration: registration)
            let value = try await PullPayload.decode(fresh, for: query)
            try self.validPull(registration, epoch: epoch)
            // A temporary failure must still offer a real retry.
            if value.reusable {
                try await self.store.savePull(
                    fresh,
                    key: key,
                    scope: grant.scope,
                    registration: registration,
                )
            }
            return value
        }
        try validPull(registration, epoch: epoch)
        return value
    }

    public func pullPatch(
        _ review: PullReview,
        fileID: String,
        context: Int = 3,
    ) async throws -> PullPatch {
        try await pullPatch(review.target(fileID), context: context)
    }

    public func previewPatch(_ start: PullReviewStart, file: PullFile) async throws -> PullPatch {
        guard start.page.files.contains(file) else { throw ReviewClientError.changed }
        let read = PullRead(
            id: start.metadata.summary.id,
            registration: start.repository.registration,
            comparison: start.page.request.comparison,
            fileID: file.id,
        )
        let patch = try await pullPatch(read, context: 3)
        guard patch.file == file else { throw ReviewClientError.invalidResponse }
        return patch
    }

    private func pullPatch(_ read: PullRead, context: Int) async throws -> PullPatch {
        let fileID = read.fileID
        let value = try await payload(
            .patch(read, context: context),
            registration: read.registration,
            key: .patch(read.comparison, fileID, context),
        )
        guard case let .patch(patch) = value else { throw ReviewClientError.invalidResponse }
        return patch
    }

    /// The patch and syntax have separate cache keys. Old installations already
    /// have plain patches, which must stay readable when the mini is offline.
    public func pullSyntax(_ target: PullRead, context: Int) async throws -> SyntaxPatch {
        let value = try await payload(
            .syntax(.patch(target, context: context)),
            registration: target.registration,
            key: .syntax(
                comparison: target.comparison,
                fileID: target.fileID,
                context: context,
                version: 1,
            ),
        )
        guard case let .syntax(spans) = value else { throw ReviewClientError.invalidResponse }
        return spans
    }

    public func pullDocument(
        _ review: PullReview,
        fileID: String,
        side: PullSide,
    ) async throws -> PullMarkdown {
        let read = review.target(fileID)
        let value = try await payload(
            .document(read, side: side),
            registration: read.registration,
            key: .document(read.comparison, fileID, side),
        )
        guard case let .document(document) = value else { throw ReviewClientError.invalidResponse }
        return document
    }

    public func pullDocumentAsset(
        _ review: PullReview,
        fileID: String,
        side: PullSide,
        assetID: String,
    ) async throws -> Data {
        let read = review.target(fileID)
        let value = try await payload(
            .documentAsset(read, side: side, assetID: assetID),
            registration: read.registration,
            key: .documentAsset(read.comparison, fileID, side, assetID),
        )
        guard case let .image(bytes) = value else { throw ReviewClientError.invalidResponse }
        return bytes
    }

    public func pullImage(
        _ review: PullReview,
        fileID: String,
        side: PullSide,
    ) async throws -> Data {
        let read = review.target(fileID)
        let value = try await payload(
            .image(read, side: side),
            registration: read.registration,
            key: .image(read.comparison, fileID, side),
        )
        guard case let .image(bytes) = value else { throw ReviewClientError.invalidResponse }
        return bytes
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
