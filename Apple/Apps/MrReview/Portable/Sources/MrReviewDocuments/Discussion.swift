import Foundation
import MrReviewAPI

extension PlanLibrary {
    /// Poll only the validated checkout records. Mapping every target would
    /// require rereading each live plan and enumerating Git for every series.
    public func discussionSummary(series: String) throws -> ReviewDiscussion {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let index = try DiscussionIndex(root: transaction.root, series: series)
        try transaction.verify()
        return ReviewDiscussion(
            issues: index.issues,
            digest: index.digest(notes: false),
            unreferencedEvidence: index.unreferencedEvidence.sorted(),
            guidanceDigest: index.digest(notes: true),
        )
    }

    /// Include detached and closed records. Callers must surface issues even
    /// when the other records could be verified.
    public func discussion(series: String, revision: String? = nil) throws -> ReviewDiscussion {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let index = try DiscussionIndex(root: transaction.root, series: series)
        let content: ReviewContent
        var earlier: [GuidanceNote]?
        if let revision {
            let archive = try Archive(series: transaction.root, name: series)
            content = try archive.read(revision).content
            if let references = try archive.entry(revision).guidance {
                earlier = try DiscussionIndex.captured(
                    references,
                    root: transaction.root,
                    series: series,
                )
                .compactMap { $0.note(in: content, revision: revision) }
            }
        } else {
            content = try readLocked(series: series).content
        }
        try transaction.verify()
        return index.discussion(in: content, revision: revision, earlier: earlier)
    }

    public func discussionEvidence(series: String, digest: String) throws -> Data {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let index = try DiscussionIndex(root: transaction.root, series: series)
        guard index.evidence.contains(digest)
        else { throw DiscussionError.invalid("No referenced evidence with that digest.") }
        let bytes = try DiscussionIndex.evidenceBytes(root: transaction.root, digest: digest)
        try transaction.verify()
        return bytes
    }

    /// The trusted caller supplies the actor and assignment channel. Recheck
    /// any revocable grant while holding the same lock as local command writes.
    public func apply(
        series: String,
        mutation: DiscussionMutation,
        actor: DiscussionActor,
        handler: DiscussionHandler = .batch,
        admit: (() throws -> Void)? = nil,
        validate: ((ReviewScope) throws -> Void)? = nil,
        beforeInstall: ((ReviewScope, String, DiscussionEvent) throws -> Void)? = nil,
        authorize: () throws -> Void = {},
    ) throws -> DiscussionReceipt {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        try authorize()
        guard RevisionEntry.validID(mutation.id)
        else { throw DiscussionError.invalid("Expected a lowercase operation UUID.") }
        let index = try DiscussionIndex(root: transaction.root, series: series)
        try index.requireValid()
        if let receipt = try index.replay(
            mutation,
            actor: actor,
            handler: handler,
            transaction: transaction,
        ) {
            try transaction.verify()
            try authorize()
            return receipt
        }

        try admit?()
        let action = mutation.action
        var follows: String?
        var destination = action.recordID
        if case let .post(_, _, _, draft, _, _, _) = action, let prior = index.drafts[draft] {
            let candidate = DiscussionEvent(
                id: mutation.id,
                actor: actor,
                timestamp: "",
                action: action,
            )
            guard let send = DiscussionSend(candidate, recordID: prior.recordID),
                  try send.sameDestination(as: prior)
            else {
                throw DiscussionError
                    .conflict("The draft has a different destination. Start a separate draft.")
            }
            destination = prior.recordID
            follows = prior.event.id
        }
        var file: DiscussionFile
        if let destination {
            guard let existing = index.files[destination]
            else { throw DiscussionError.conflict("Reload the missing discussion or note.") }
            file = existing
        } else {
            let isNote: Bool
            switch action {
                case .guide: isNote = true
                case .post: isNote = false
                default: throw DiscussionError.invalid("Choose an existing record.")
            }
            file = DiscussionFile(series: series, id: mutation.id, isNote: isNote)
        }

        // A promoted reply may refer to a vanished draft. Reuse only a
        // byte-identical target from that conversation or this note's history.
        func preservedTarget() throws -> DiscussionContext? {
            guard case let .guide(anchor?, _, _, _, _, message, note, _, _) = action
            else { return nil }
            let source = message.flatMap { index.operations[$0] }
            for id in [source, note].compactMap(\.self) {
                for event in index.files[id]?.record.events ?? [] {
                    if let context = event.context,
                       try discussionJSON(context.anchor) ==
                       discussionJSON(anchor)
                    {
                        return context
                    }
                }
            }
            return nil
        }
        let preserved = try preservedTarget()
        func source() throws -> SeriesSnapshot? {
            if case let .guide(_, _, _, .page(page), _, _, _, _, _) = action {
                guard try readLocked(series: series).content.pages
                    .contains(where: { $0.path.utf8.elementsEqual(page.utf8) })
                else {
                    throw DiscussionError.conflict("Choose a current guidance scope.")
                }
            }
            guard preserved == nil, follows == nil, let anchor = action.target else { return nil }
            if let revision = anchor.revision {
                return try Archive(series: transaction.root, name: series).read(revision)
            }
            return try readLocked(series: series)
        }
        let viewed = mutation.messageVersion
        func verifyVersion() throws {
            switch action {
                case .post, .reply:
                    guard let viewed else {
                        throw DiscussionError
                            .invalid(
                                "Identify the draft or named revision you read before replying.",
                            )
                    }
                    if case let .post(anchor, _, _, _, _, nil, _) = action {
                        guard viewed == anchor.version else {
                            throw DiscussionError
                                .conflict("A new thread must identify its selected source.")
                        }
                        // An edited version of the same draft can still cite the
                        // first verified source after the live draft has moved.
                        if follows != nil {
                            return
                        }
                    }
                    if handler == .immediate, case let .reply(_, request, _, _, _) = action,
                       let position = file.record.events.firstIndex(where: { $0.id == request }),
                       let original = file.record.events[...position].compactMap(\.context).last,
                       original.anchor.version == viewed
                    {
                        return
                    }
                    let actual: String = if let revision = viewed.revision {
                        try Archive(series: transaction.root, name: series).read(revision).content
                            .digest
                    } else {
                        try readLocked(series: series).content.digest
                    }
                    guard viewed.digest == actual else {
                        throw DiscussionError
                            .conflict("The version you read changed. Recheck it before posting.")
                    }
                default:
                    guard viewed == nil
                    else {
                        throw DiscussionError.invalid("Only messages carry a viewed version.")
                    }
            }
        }
        try verifyVersion()
        let snapshot = try source()
        let context = try preserved ?? action.target.flatMap { try snapshot?.content.capture($0) }
        let event = DiscussionEvent(
            id: mutation.id,
            actor: actor,
            timestamp: Date().ISO8601Format(),
            action: action,
            viewed: viewed,
            authorizingDigest: mutation.authorizingDigest,
            context: context,
            follows: follows,
        )
        try index.verifyLinks(event, recordID: file.record.id)
        try file.append(event, handler: handler)
        try index.checkCapacity(file)
        _ = try DiscussionFile(
            series: series,
            id: file.record.id,
            isNote: file.record.isNote,
            bytes: file.bytes,
        )

        if let asset = context?.asset, !index.evidence.contains(asset.digest),
           !index.unreferencedEvidence.contains(asset.digest)
        {
            guard let bytes = snapshot?.assets[asset.id],
                  Identity.digest(bytes) == asset.digest
            else {
                throw DiscussionError.conflict("The original figure is no longer available.")
            }
            try transaction.install(
                folder: "evidence",
                file: asset.digest + ".source",
                previous: nil,
                bytes: bytes,
                authorize: authorize,
            )
        }
        let id = file.record.id
        try transaction.install(
            folder: file.record.isNote ? "guidance" : "threads",
            file: id + ".md",
            previous: index.files[id].map { Identity.digest($0.bytes) },
            bytes: file.bytes,
        ) {
            try verifyVersion()
            guard try source()?.content.digest == snapshot?.content.digest else {
                throw DiscussionError
                    .conflict("The source changed while saving. Review the original target.")
            }
            if let asset = context?.asset {
                _ = try DiscussionIndex.evidenceBytes(
                    root: transaction.root,
                    digest: asset.digest,
                )
            }
            if validate != nil || beforeInstall != nil {
                let current = try scope(series: series, transaction: transaction)
                guard current.latestEvents[id] == index.files[id]?.record.events.last?.id else {
                    throw DiscussionError
                        .conflict("Review inputs changed while preparing this event.")
                }
                try validate?(current)
                try beforeInstall?(current, id, event)
                guard try scope(series: series, transaction: transaction).fingerprint == current
                    .fingerprint
                else {
                    throw DiscussionError.conflict("Review inputs changed before saving.")
                }
            }
            try authorize()
        }
        try transaction.verify()
        try authorize()
        return DiscussionReceipt(recordID: id, eventID: event.id)
    }
}

extension DiscussionIndex {
    /// Two devices may send one version under distinct operation IDs. Remember
    /// the second ID privately so it cannot later be reused for another action.
    /// This alias never counts as a save without the verified event in Git.
    fileprivate func replay(
        _ mutation: DiscussionMutation,
        actor: DiscussionActor,
        handler: DiscussionHandler,
        transaction: DiscussionTransaction,
    ) throws -> DiscussionReceipt? {
        let admin = transaction.admin
        let alias = "mr-review-retry-" + Identity.key([transaction.registration, mutation.id])
        let savedAlias = try admin.exists(alias, directory: false) ? String(
            decoding: admin.read(alias, limit: 36),
            as: UTF8.self,
        ) : nil
        var eventID = savedAlias ?? mutation.id
        if savedAlias == nil, operations[eventID] == nil {
            guard case let .post(_, _, _, _, version, _, _) = mutation.action,
                  let prior = versions[version] else { return nil }
            eventID = prior.event.id
        }
        guard let id = operations[eventID], let file = files[id],
              let event = file.record.events.first(where: { $0.id == eventID }),
              try discussionJSON(event.actor) == discussionJSON(actor),
              file.handlers[eventID] == handler,
              event.viewed == mutation
                  .messageVersion || (event.viewed == nil && mutation.viewed == nil),
              event.authorizingDigest == mutation.authorizingDigest,
              try discussionJSON(event.action) == discussionJSON(mutation.action)
        else {
            throw DiscussionError
                .conflict(
                    "Send \(eventID) has different input. Inspect the saved message or transfer its pending request.",
                )
        }
        if savedAlias == nil, eventID != mutation.id {
            let stage = "mr-review-retry-stage-" + UUID().uuidString.lowercased()
            try admin.writeNew(stage, bytes: Data(eventID.utf8))
            try admin.install(stage, into: admin, as: alias)
            try admin.syncDirectory()
        }
        return DiscussionReceipt(recordID: id, eventID: eventID, replayed: true)
    }
}

extension DiscussionAnchor {
    fileprivate var version: DiscussionVersion {
        .init(revision: revision, digest: digest)
    }
}

extension DiscussionMutation {
    fileprivate var messageVersion: DiscussionVersion? {
        if let viewed {
            return viewed
        }
        if case let .post(anchor, _, _, _, _, nil, _) = action {
            return anchor.version
        }
        return nil
    }
}
