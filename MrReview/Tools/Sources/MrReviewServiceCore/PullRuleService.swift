import Foundation
import MrReviewAPI
import MrReviewDocuments

/// All paired devices belong to one owner. A new repository registration,
/// another PR, or a close and reopen must never inherit an old write.
struct RuleScope: Codable, Hashable {
    let registration: UUID
    let number: Int

    init(registration: UUID, number: Int) {
        self.registration = registration
        self.number = number
    }

    init(_ target: PullRead) {
        registration = target.registration
        number = target.id.number
    }
}

struct RuleOverrides: Codable, Equatable {
    struct Choice: Codable, Equatable {
        let comparison: String
        let file: PullFile
        let level: PullCriticality
        var suspended: String?
    }

    struct Record: Codable, Equatable {
        var version: UUID
        var choice: Choice?
    }

    let closure: String?
    let open: Bool
    let generation: UUID
    // The optional field keeps choices saved before protocol viewers readable.
    var protocolViewer: Bool?
    var files: [Data: Record] = [:]

    init(_ status: GitHubPulls.RuleStatus) {
        closure = status.closure
        generation = UUID()
        open = status.summary.state == "OPEN"
    }

    func matches(_ status: GitHubPulls.RuleStatus) -> Bool {
        closure == status.closure && open == (status.summary.state == "OPEN")
    }

    func record(_ key: Data) -> Record {
        files[key] ?? Record(version: generation, choice: nil)
    }
}

struct RuleResultCache {
    struct Key: Hashable {
        let target: PullRead
        let preview: Bool
        let version: UUID
    }

    private var values: [Key: PullRuleResult] = [:]

    subscript(key: Key) -> PullRuleResult? {
        get { values[key] }
        set {
            // Cache only small complete results. In particular a transient
            // settings read failure must be retryable on the very next read.
            guard let newValue, newValue.classification.warnings.isEmpty,
                  let bytes = try? JSONEncoder().encode(newValue),
                  bytes.count <= 262_144 else { return }
            if values.count >= 128, let first = values.keys.first {
                values[first] = nil
            }
            values[key] = newValue
        }
    }
}

private struct RuleInput: Sendable {
    let target: PullRead
    let pin: PinnedPull
    let file: PullFile
    let key: Data

    init(_ target: PullRead, files: PullFiles) throws {
        let pin = try files.read(target.comparison, id: target.id)
        guard let file = pin.diff.files.first(where: { $0.id == target.fileID }),
              let path = (file.new ?? file.old)?.rawPath else { throw Access.missing }
        self.target = target
        self.pin = pin
        self.file = file
        key = path
    }

    func evaluate(
        files: PullFiles,
        record: RuleOverrides.Record,
        preview: Bool,
    ) throws -> PullRuleResult {
        let tree = preview ? pin.diff.head : pin.diff.base
        let patch = try files.rulePatch(pin, fileID: file.id, target: target)
        let inherited = files.ruleTrees.classify(
            git: files.git,
            commit: tree,
            patch: patch,
            focus: pin.focus,
        )
        let choice = preview ? nil : record.choice
        var suspended = choice?.suspended
        if let choice, suspended == nil {
            if choice.file.old != file.old || choice.file.new != file.new || choice.file
                .status != file.status
            {
                suspended = "The file changed. Review it before applying the override again."
            } else if !inherited.warnings.isEmpty || inherited.settings {
                suspended = "The settings could not be applied safely. Keep this change visible."
            } else if choice.comparison != target.comparison, choice.level != .critical {
                // Compare every inherited critical range, including a newly
                // critical line replacing another with the same total count.
                do {
                    let old = try files.read(choice.comparison, id: target.id)
                    let previous = try files.rulePatch(old, fileID: choice.file.id)
                    let before = files.ruleTrees.classify(
                        git: files.git,
                        commit: old.diff.base,
                        patch: previous,
                        focus: old.focus,
                    )
                    if inherited.introducesCritical(comparedTo: before) {
                        suspended = "The rules may now mark more edits critical. Review them before reapplying."
                    }
                } catch {
                    suspended = "The previous comparison is unavailable. Review the inherited rules again."
                }
            }
        }
        let classification: PullClassification
        if let choice, suspended == nil {
            classification = files.ruleTrees.classify(
                git: files.git,
                commit: tree,
                patch: patch,
                focus: pin.focus,
                level: choice.level,
            )
            if !classification.warnings
                .isEmpty
            {
                suspended = "The override could not be applied safely."
            }
        } else {
            classification = inherited
        }
        return PullRuleResult(
            classification: classification,
            tree: tree,
            version: record.version,
            override: suspended == nil ? choice?.level : nil,
            suspended: suspended,
        )
    }
}

extension Library {
    private static let noRuleVersion = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

    func ruleVersion(token: String) throws -> UUID {
        _ = try authorize(token)
        return state.ruleVersion ?? Self.noRuleVersion
    }

    private func saveRules(_ values: [RuleScope: RuleOverrides], hint: Bool) throws {
        guard values != (state.ruleOverrides ?? [:]) else { return }
        var next = state
        next.ruleOverrides = values
        if hint {
            next.ruleVersion = UUID()
        }
        try store.save(next)
        notify(changed: hint, resource: .rules)
    }

    /// Inspect saved choices when opening a new comparison, including files the
    /// user never scrolls to. A later revert must not silently restore a fold.
    func reconcileRuleChoices(
        _ pin: PinnedPull,
        comparison: String,
        source: PullRepository,
        token: String?,
    ) async throws {
        let id = pin.metadata.summary.id
        let scope = RuleScope(registration: source.registration, number: id.number)
        guard let previous = state.ruleOverrides?[scope],
              !previous.open || pin.metadata.summary.state != "OPEN" ||
              previous.files.values.contains(where: { record in
                  guard let choice = record.choice else { return false }
                  return choice.suspended == nil && choice.comparison != comparison
              }) else { return }
        let status = try await ruleStatus(id: id, source: source, token: token, fresh: true)
        guard status.summary == pin.metadata.summary else { throw Access.stale }
        let current = try lifetime(scope, status: status)
        guard current.open else { return }
        let checked = try await checkedPull(id, source, token) { files in
            var updated = current
            for (key, record) in current.files {
                guard let choice = record.choice, choice.suspended == nil,
                      choice.comparison != comparison else { continue }
                let samePath = pin.diff.files.filter { ($0.new ?? $0.old)?.rawPath == key }
                let candidates = samePath.isEmpty ? pin.diff.files
                    .filter { $0.old?.rawPath == key } : samePath
                var destination = key
                let reason: String?
                if candidates.count == 1, let file = candidates.first {
                    let target = PullRead(
                        id: id,
                        registration: source.registration,
                        comparison: comparison,
                        fileID: file.id,
                    )
                    let input = try RuleInput(target, files: files)
                    reason = try input.evaluate(files: files, record: record, preview: false)
                        .suspended
                    if updated.files[input.key] == nil {
                        destination = input.key
                    }
                } else {
                    reason = "The original file is missing or ambiguous. Review it before reapplying."
                }
                guard let reason else { continue }
                var suspended = choice
                suspended.suspended = reason
                updated.files[key] = .init(version: UUID(), choice: nil)
                updated.files[destination] = .init(version: UUID(), choice: suspended)
            }
            return updated
        }
        // A simultaneous save can otherwise discard a suspension for a
        // different file. Require another open before showing this comparison.
        guard state.ruleOverrides?[scope] == current else { throw Access.stale }
        guard checked != current else { return }
        var values = state.ruleOverrides ?? [:]
        values[scope] = checked
        try saveRules(values, hint: true)
    }

    func reconcileRuleLifetimes(
        _ listing: GitHubPulls.Inventory,
        source: PullRepository,
        before: [RuleScope: RuleOverrides],
    ) throws {
        let retained = (state.ruleOverrides ?? [:]).filter { scope, values in
            // A successful owner edit rechecks GitHub. An older inventory
            // completing after that save cannot expire the new choice.
            guard scope.registration == source.registration,
                  before[scope] == values else { return true }
            guard let status = listing.lifetimes[scope.number] else { return !values.open }
            return values.matches(status)
        }
        try saveRules(retained, hint: true)
    }

    func ruleStatus(
        id: PullID,
        source: PullRepository,
        token: String?,
        fresh: Bool,
    ) async throws -> GitHubPulls.RuleStatus {
        let enabled = try enabled(id.repository)
        guard enabled.source == source else { throw Access.stale }
        let scope = RuleScope(registration: source.registration, number: id.number)
        let previous = state.ruleOverrides?[scope]?.generation
        let result: Result<GitHubPulls.RuleStatus, any Error>
        do { result = try await .success(pullDiscovery.ruleStatus(
            enabled,
            number: id.number,
            fresh: fresh,
        )) } catch {
            handleDenial(error, source: source)
            result = .failure(error)
        }
        guard try pullSource(id: id, token: token) == source else { throw Access.stale }
        try Task.checkCancellation()
        let status = try result.get()
        let latest = state.ruleOverrides?[scope]
        guard latest?.generation == previous || latest?.matches(status) == true
        else { throw Access.stale }
        return status
    }

    private func lifetime(
        _ scope: RuleScope,
        status: GitHubPulls.RuleStatus,
    ) throws -> RuleOverrides {
        let previous = state.ruleOverrides?[scope]
        if let previous, previous.matches(status) {
            return previous
        }
        let next = RuleOverrides(status)
        var values = state.ruleOverrides ?? [:]
        values[scope] = next
        try saveRules(values, hint: previous != nil)
        return next
    }

    private func input(
        _ target: PullRead,
        source: PullRepository,
        token: String?,
    ) async throws -> RuleInput {
        guard source.registration == target.registration else { throw Access.stale }
        return try await checkedPull(target.id, source, token) { try RuleInput(target, files: $0) }
    }

    /// An explanation can run with the service stopped. Never create a choice,
    /// reset a lifetime or persist a suspension as a side effect of this command.
    func explainRules(_ target: PullRead, source: PullRepository) async throws -> PullRuleResult {
        let input = try await input(target, source: source, token: nil)
        let status = try await ruleStatus(id: target.id, source: source, token: nil, fresh: true)
        guard status.summary == input.pin.metadata.summary else { throw Access.stale }
        let scope = RuleScope(target)
        let saved = state.ruleOverrides?[scope]
        let record: RuleOverrides.Record = if let saved,
                                              saved.matches(status)
        {
            saved.record(input.key)
        } else {
            .init(version: Self.noRuleVersion, choice: nil)
        }
        let result = try await checkedPull(target.id, source, nil) { files in
            try input.evaluate(files: files, record: record, preview: false)
        }
        guard saved == state.ruleOverrides?[scope] else { throw Access.stale }
        return result
    }

    func pullRules(
        _ target: PullRead,
        preview: Bool,
        token: String?,
    ) async throws -> PullRuleResult {
        let source = try pullSource(id: target.id, token: token)
        let input = try await input(target, source: source, token: token)
        if preview {
            let key = RuleResultCache.Key(
                target: target,
                preview: true,
                version: Self.noRuleVersion,
            )
            if let cached = ruleCache[key] {
                return cached
            }
            let result = try await checkedPull(target.id, source, token) { files in
                try input.evaluate(
                    files: files,
                    record: .init(version: Self.noRuleVersion, choice: nil),
                    preview: true,
                )
            }
            ruleCache[key] = result
            return result
        }
        let status = try await ruleStatus(id: target.id, source: source, token: token, fresh: false)
        let scope = RuleScope(target)
        let values = try lifetime(scope, status: status)
        var record = values.record(input.key)
        let key = RuleResultCache.Key(target: target, preview: preview, version: record.version)
        if let cached = ruleCache[key] {
            return cached
        }
        let saved = record
        let result = try await checkedPull(target.id, source, token) { files in
            try input.evaluate(files: files, record: saved, preview: preview)
        }
        guard state.ruleOverrides?[scope]?.record(input.key) == record else { throw Access.stale }
        // Reading an old pin must never suspend the choice in today's review.
        if let reason = result.suspended, record.choice?.suspended == nil {
            let current = try await ruleStatus(
                id: target.id,
                source: source,
                token: token,
                fresh: true,
            )
            guard try lifetime(scope, status: current).record(input.key) == record
            else { throw Access.stale }
            guard current.summary == input.pin.metadata.summary else { return result }
            record.choice?.suspended = reason
            record.version = UUID()
            try replace(record, scope: scope, key: input.key)
            return PullRuleResult(
                classification: result.classification,
                tree: result.tree,
                version: record.version,
                override: result.override,
                suspended: reason,
            )
        }
        if result.suspended == nil {
            ruleCache[key] = result
        }
        return result
    }

    private func replace(_ record: RuleOverrides.Record, scope: RuleScope, key: Data) throws {
        var values = state.ruleOverrides ?? [:]
        guard values[scope] != nil else { throw Access.stale }
        values[scope]?.files[key] = record
        try saveRules(values, hint: true)
    }

    func overrideRules(
        _ target: PullRead,
        level: PullCriticality?,
        version: UUID,
        token: String,
    ) async throws -> PullRuleResult {
        let source = try pullSource(id: target.id, token: token)
        let input = try await input(target, source: source, token: token)
        let scope = RuleScope(target)
        guard state.ruleOverrides?[scope]?.record(input.key).version == version
        else { throw Access.stale }
        let choice = level.map { RuleOverrides.Choice(
            comparison: target.comparison,
            file: input.file,
            level: $0,
        ) }
        let next = RuleOverrides.Record(version: UUID(), choice: choice)
        let result = try await checkedPull(target.id, source, token) { files in
            try input.evaluate(files: files, record: next, preview: false)
        }
        let status = try await ruleStatus(id: target.id, source: source, token: token, fresh: true)
        let values = try lifetime(scope, status: status)
        guard values.open, values.record(input.key).version == version,
              status.summary == input.pin.metadata.summary else { throw Access.stale }
        guard level == nil ||
            (!result.classification.settings && result.classification.warnings.isEmpty && result
                .suspended == nil)
        else { throw Access.invalid }
        try replace(next, scope: scope, key: input.key)
        return result
    }

    func previewRules(
        _ destination: PullDestination,
        token: String,
    ) async throws -> PullRulePreview {
        let source = try pullSource(id: destination.id, token: token)
        guard source.registration == destination.registration else { throw Access.stale }
        let pin = try await checkedPull(destination.id, source, token) { files in
            try files.read(destination.comparison, id: destination.id)
        }
        return try await preview(pin, source: source, token: token, candidate: nil)
    }
}

extension Library {
    func setProtocolViewer(_ pin: PullDestination, enabled: Bool, token: String) async throws {
        let source = try pullSource(id: pin.id, token: token)
        guard source.registration == pin.registration else { throw Access.stale }
        _ = try await checkedPull(pin.id, source, token) { try $0.read(pin.comparison, id: pin.id) }
        let status = try await ruleStatus(id: pin.id, source: source, token: token, fresh: true)
        let scope = RuleScope(registration: source.registration, number: pin.id.number)
        var choices = try lifetime(scope, status: status)
        choices.protocolViewer = enabled ? true : nil
        var saved = state.ruleOverrides ?? [:]
        saved[scope] = choices
        try saveRules(saved, hint: true)
    }

    func temporaryProtocolViewer(
        _ pin: PullDestination,
        source: PullRepository,
        token: String,
    ) async throws -> Bool {
        let scope = RuleScope(registration: source.registration, number: pin.id.number)
        guard state.ruleOverrides?[scope]?.protocolViewer == true else { return false }
        let status = try await ruleStatus(id: pin.id, source: source, token: token, fresh: false)
        return try lifetime(scope, status: status).protocolViewer == true
    }
}
