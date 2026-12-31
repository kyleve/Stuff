import Foundation
import RegionKit
@testable import WhereCore

/// Phase 01 only. Small integers stand for stable fixture identities. One value is the entire
/// simulated durable image of a single installation. Only copies of edits cross the test queue.
struct CloudSyncReplica: Codable {
    struct Field: Hashable, Codable, Comparable {
        let object: Int
        let column: Int

        static func < (lhs: Self, rhs: Self) -> Bool {
            (lhs.object, lhs.column) < (rhs.object, rhs.column)
        }

        static func region(_ object: Int) -> Self {
            .init(object: object, column: 0)
        }

        static func arrival(_ object: Int) -> Self {
            .init(object: object, column: 1)
        }

        static func departure(_ object: Int) -> Self {
            .init(object: object, column: 2)
        }
    }

    enum Value: Hashable, Codable {
        case region(Region)
        case window(PlannedStay.DateWindow)
        case scalar(Int)
        case opaque(Data)
        case clear
        case deleted
    }

    struct Scope: Hashable, Codable {
        let account: Int
        let generation: Int
    }

    struct Commit: Hashable, Codable, Comparable {
        let writer: Int
        let sequence: Int

        static func < (lhs: Self, rhs: Self) -> Bool {
            (lhs.writer, lhs.sequence) < (rhs.writer, rhs.sequence)
        }
    }

    struct Requirement: Hashable, Codable {
        let field: Field
        let commit: Commit
    }

    struct Edit: Hashable, Codable {
        let scope: Scope
        let commit: Commit
        let field: Field
        let members: [Field]
        var inherited: [Requirement]?
        let seen: [Int: Int]
        let time: Int
        var minimum: Int
        var value: Value

        var requirements: [Requirement] {
            members.map { Requirement(field: $0, commit: commit) } + (inherited ?? [])
        }

        func covers(_ target: Commit) -> Bool {
            commit == target || seen[target.writer, default: 0] >= target.sequence
        }

        static func earlier(_ lhs: Self, _ rhs: Self) -> Bool {
            (lhs.time, lhs.commit) < (rhs.time, rhs.commit)
        }
    }

    enum Failure: Error {
        case wrongScope
        case reusedIdentity
        case invalidGroup
        case staleDraft
        case unavailable
    }

    let writer: Int
    let store: Int
    let scope: Scope
    let reader: Int
    var verified: Bool
    private(set) var required = 6
    private(set) var sequence = 0
    private(set) var applications = 0
    private(set) var staged: [Edit] = []
    private(set) var incompatible: [Requirement: Data] = [:]
    var current: [Field: [Edit]] = [:]
    var pending: [Edit] = []

    init(
        writer: Int,
        store: Int = 1,
        scope: Scope = Scope(account: 1, generation: 1),
        reader: Int = 7,
        verified: Bool = true,
    ) {
        self.writer = writer
        self.store = store
        self.scope = scope
        self.reader = reader
        self.verified = verified
    }

    func winner(_ field: Field) -> Edit? {
        guard verified, reader >= required else { return nil }
        return current[field]?.max(by: Edit.earlier)
    }

    /// Requests for the scripted queue. A dependency already staged can in turn
    /// have missing members, so inspect the entire staging area.
    var missing: Set<Requirement> {
        Set(staged.flatMap(\.requirements).filter { requirement in
            current[requirement.field]?.contains { $0.covers(requirement.commit) } != true
                && !staged
                .contains { $0.field == requirement.field && $0.covers(requirement.commit) }
        })
    }

    /// This fixture edits existing fields with a single known revision. A remote
    /// change to an untouched field should survive. If an edited field has new
    /// evidence, the old draft cannot claim to have observed it.
    mutating func save(
        draft: [Field: Value],
        relativeTo baseline: [Field: Edit],
        at time: Int,
    ) throws -> [Edit] {
        let changes = draft.filter { baseline[$0.key]?.value != $0.value }
        for field in changes.keys {
            guard let original = baseline[field], current[field] == [original] else {
                throw Failure.staleDraft
            }
        }
        return try save(changes, at: time)
    }

    /// A repeated patch must leave the logical sequence and the queue alone.
    @discardableResult
    mutating func save(_ changes: [Field: Value], at time: Int, minimum: Int = 6) throws -> [Edit] {
        guard verified, reader >= max(minimum, required) else { throw Failure.unavailable }
        let changed = changes.filter { winner($0.key)?.value != $0.value }
        guard !changed.isEmpty else { return [] }
        let commit = Commit(writer: writer, sequence: sequence + 1)
        let members = changed.keys.sorted()
        let edits = try members.map { field in
            guard let value = changed[field] else { throw Failure.invalidGroup }
            var seen: [Int: Int] = [:]
            let previous = current[field] ?? []
            for prior in previous {
                seen.merge(prior.seen, uniquingKeysWith: max)
                seen[prior.commit.writer] = prior.commit.sequence
            }
            let inherited = requirements(
                for: field,
                value: value,
                replacing: previous,
                members: members,
            )
            return Edit(
                scope: scope,
                commit: commit,
                field: field,
                members: members,
                inherited: inherited.isEmpty ? nil : inherited,
                seen: seen,
                time: time,
                minimum: max(minimum, required),
                value: value,
            )
        }
        guard apply(edits) else { throw Failure.invalidGroup }
        sequence = commit.sequence
        required = max(required, minimum)
        pending.append(contentsOf: edits)
        reconsiderStagedEdits()
        return edits
    }

    /// A replacement arriving first must still wait for surviving siblings of its
    /// predecessor. A date also depends on the opposite endpoint used to validate it.
    private func requirements(
        for field: Field,
        value: Value,
        replacing previous: [Edit],
        members: [Field],
    ) -> [Requirement] {
        var result: [Requirement] = []
        func require(_ dependency: Requirement) {
            guard !members.contains(dependency.field) else { return }
            // One writer's later edit of a field covers its own earlier edits.
            if let index = result.firstIndex(where: {
                $0.field == dependency.field && $0.commit.writer == dependency.commit.writer
            }) {
                if result[index].commit < dependency.commit {
                    result[index] = dependency
                }
            } else {
                result.append(dependency)
            }
        }
        for prior in previous {
            for other in prior.members where other != field {
                require(Requirement(field: other, commit: prior.commit))
            }
            for dependency in prior.inherited ?? [] {
                require(dependency)
            }
        }
        switch value {
            case .window:
                let other: Field = field == .arrival(field.object) ? .departure(field.object) :
                    .arrival(field.object)
                if let endpoint = winner(other) {
                    require(Requirement(field: other, commit: endpoint.commit))
                }
            case .region, .scalar, .opaque, .clear, .deleted:
                break
        }
        return result
    }

    /// This outbox contains one writer's saves. A later local edit to the same field
    /// already carries its predecessors. Keep the original dependencies on other fields.
    mutating func consolidate() {
        var retained: Set<Field> = []
        pending = Array(pending.reversed().filter { retained.insert($0.field).inserted }.reversed())
    }

    /// The upload receipt belongs to a particular installation. A restored store can have
    /// the same account, writer and pending edits as the store it replaced.
    struct Upload: Codable {
        let store: Int
        let edits: [Edit]
    }

    func upload() -> Upload {
        Upload(store: store, edits: pending)
    }

    mutating func acknowledge(_ sent: Upload) {
        guard sent.store == store else { return }
        let accepted = Set(sent.edits)
        pending.removeAll { accepted.contains($0) }
    }

    private struct Header: Decodable {
        let scope: Scope
        let commit: Commit
        let field: Field
        let minimum: Int
    }

    enum Admission {
        case accepted
        case duplicate
        case obsolete
        case incompatible
    }

    private func obsolete(_ commit: Commit, for field: Field) -> Bool {
        current[field]?.contains { $0.commit != commit && $0.covers(commit) } == true
    }

    /// Inspect only the stable envelope on the wire. A v6 reader may have no
    /// decoder at all for a v7 value. Preserve those exact bytes across restarts.
    @discardableResult
    mutating func receive(_ data: Data) throws -> Admission {
        let header = try JSONDecoder().decode(Header.self, from: data)
        guard header.scope == scope else { throw Failure.wrongScope }
        let identity = Requirement(field: header.field, commit: header.commit)
        if let original = incompatible[identity] {
            guard original == data else { throw Failure.reusedIdentity }
            return .duplicate
        }
        if obsolete(header.commit, for: header.field) {
            return .obsolete
        }
        if header.minimum > reader {
            if current[header.field]?.contains(where: { $0.commit == header.commit }) == true
                || staged
                .contains(where: { $0.field == header.field && $0.commit == header.commit })
            {
                throw Failure.reusedIdentity
            }
            required = max(required, header.minimum)
            incompatible[identity] = data
            return .incompatible
        }
        return try receive(JSONDecoder().decode(Edit.self, from: data))
    }

    /// Already decoded, compatible edits. Delivery itself is not an acknowledgement.
    @discardableResult
    mutating func receive(_ edit: Edit) throws -> Admission {
        guard edit.scope == scope else { throw Failure.wrongScope }
        guard incompatible[Requirement(field: edit.field, commit: edit.commit)] == nil else {
            throw Failure.reusedIdentity
        }
        guard edit.minimum <= reader else { throw Failure.unavailable }
        guard edit.members.contains(edit.field) else { throw Failure.invalidGroup }
        let known = current[edit.field] ?? []
        if let duplicate = known.first(where: { $0.commit == edit.commit })
            ?? staged.first(where: { $0.field == edit.field && $0.commit == edit.commit })
        {
            guard duplicate == edit else { throw Failure.reusedIdentity }
            return .duplicate
        }

        if obsolete(edit.commit, for: edit.field) {
            return .obsolete
        }
        required = max(required, edit.minimum)
        staged.append(edit)
        if reader >= required {
            reconsiderStagedEdits()
        }
        return .accepted
    }

    /// A local correction can make an earlier import valid even if the network
    /// never delivers another packet. Revisit waiting groups after either change.
    private mutating func reconsiderStagedEdits() {
        var index = 0
        while index < staged.count {
            if let ready = group(startingAt: staged[index]), apply(ready) {
                staged.removeAll { candidate in ready.contains(candidate) }
                index = 0
            } else {
                // A conflict on one object must not block unrelated complete work.
                index += 1
            }
        }
    }

    /// A later edit can discharge a missing member only if its own dependencies are
    /// satisfied as well. Follow these edges until the group closes or we find a gap.
    private func group(startingAt first: Edit) -> [Edit]? {
        var result = [first]
        var index = 0
        while index < result.count {
            let edit = result[index]
            index += 1
            for requirement in edit.requirements {
                let field = requirement.field
                if current[field]?
                    .contains(where: { $0.covers(requirement.commit) }) == true
                {
                    continue
                }
                if result
                    .contains(where: { $0.field == field && $0.covers(requirement.commit) })
                {
                    continue
                }
                guard let match = staged.first(where: {
                    $0.field == field && $0.covers(requirement.commit)
                }) else { return nil }
                result.append(match)
            }
        }
        return result
    }

    /// Build a small write set. Do not copy or scan all the other objects on each save.
    private mutating func apply(_ edits: [Edit]) -> Bool {
        var updates: [Field: [Edit]] = [:]
        for edit in edits {
            var candidates = updates[edit.field] ?? current[edit.field] ?? []
            guard !candidates.contains(where: { $0.covers(edit.commit) }) else { continue }
            candidates.removeAll { edit.covers($0.commit) }
            candidates.append(edit)
            updates[edit.field] = candidates
        }

        func value(_ field: Field) -> Value? {
            (updates[field] ?? current[field])?.max(by: Edit.earlier)?.value
        }

        for (field, candidates) in updates {
            // Phase 01 predates the domain policies for a delete racing an edit
            // and for reversed dates. Preserve that experiment's unresolved state.
            if candidates.count > 1, candidates.contains(where: { $0.value == .deleted }) {
                return false
            }
            if case let .window(arrival) = value(.arrival(field.object)),
               case let .window(departure) = value(.departure(field.object)),
               arrival.latest > departure.earliest
            {
                return false
            }
        }
        for (field, candidates) in updates {
            current[field] = candidates
        }
        if !updates.isEmpty {
            applications += 1
        }
        return true
    }
}
