import Foundation
import MrReviewAPI
import MrReviewDocuments
import Synchronization

/// A screen of sibling snapshots should not spawn the same ls-tree processes
/// for every row. Share only immutable lookups. Candidate overlays always get
/// their own tree. The Git queue performs the work outside this short lock.
final class RuleTreeCache: Sendable {
    private struct Key: Hashable {
        let root: URL
        let commit: String
    }

    private let values = Mutex<[Key: RuleTree]>([:])

    func classify(
        git: PullGit,
        commit: String,
        patch: PullPatch,
        focus: [PullFocus],
        level: PullCriticality? = nil,
    ) -> PullClassification {
        let key = Key(root: git.root, commit: commit)
        var tree = values.withLock { $0.removeValue(forKey: key) } ?? RuleTree(
            git: git,
            commit: commit,
        )
        let result = tree.classify(patch, focus: focus, level: level)
        values.withLock { cache in
            if cache.count >= 4, let first = cache.keys.first {
                cache[first] = nil
            }
            cache[key] = tree
        }
        return result
    }
}

/// Never walk a checkout. A symlink or submodule at *any* component is a
/// warning, not an absent child config which could silently inherit a fold.
struct RuleTree: Sendable {
    let git: PullGit
    let commit: String
    var replacements: [Data: CandidateRule] = [:]
    private var objects = [Data: Entry]()
    private var blobs = [String: Data]()

    init(git: PullGit, commit: String, replacements: [Data: CandidateRule] = [:]) {
        self.git = git
        self.commit = commit
        self.replacements = replacements
    }

    private enum Entry: Sendable {
        case missing
        case tree(String)
        case file(String)
    }

    private mutating func entry(parent: String, component: String, key: Data) throws -> Entry {
        if let entry = objects[key] {
            return entry
        }
        guard PullGit.isHex(parent, length: 40) else { throw Access.invalid }
        let data = try git.git(["ls-tree", "-z", parent, "--", ":(literal)" + component])
        let entry: Entry
        if data.isEmpty {
            entry = .missing
        } else {
            guard let tab = data.firstIndex(of: 9),
                  data.dropFirst(tab + 1) == Data(component.utf8) + Data([0])
            else { throw Access.invalid }
            let fields = String(decoding: data[..<tab], as: UTF8.self).split(separator: " ")
            guard fields.count == 3,
                  PullGit.isHex(String(fields[2]), length: 40) else { throw Access.invalid }
            switch (fields[0], fields[1]) {
                case ("040000", "tree"): entry = .tree(String(fields[2]))
                case ("100644", "blob"), ("100755", "blob"): entry = .file(String(fields[2]))
                default: throw HostProblem("Settings cannot traverse a symlink or submodule.")
            }
        }
        if objects.count < 2048 {
            objects[key] = entry
        }
        return entry
    }

    mutating func read(_ path: String) throws -> Data? {
        guard PullRules.isConfigurationPath(path) else { throw Access.invalid }
        let parts = path.split(separator: "/")
        guard parts.count <= 65 else { throw Access.invalid }
        var key = Data()
        var parent: String? = commit
        var blob: String?
        for (index, component) in parts.enumerated() {
            guard let tree = parent else { break }
            key.append(47)
            key.append(contentsOf: component.utf8)
            switch try entry(parent: tree, component: String(component), key: key) {
                case .missing: parent = nil
                case let .tree(id) where index < parts.count - 1: parent = id
                case let .file(id) where index == parts.count - 1: blob = id
                default: throw HostProblem("Expected a regular settings file below directories.")
            }
        }
        if let candidate = replacements[Data(path.utf8)] {
            return candidate.content
        }
        guard let blob else { return nil }
        if let bytes = blobs[blob] {
            return bytes
        }
        let bytes = try git.bytes(blob, limit: 65536)
        if blobs.count < 64 {
            blobs[blob] = bytes
        }
        return bytes
    }

    mutating func classify(
        _ patch: PullPatch,
        focus: [PullFocus],
        level: PullCriticality? = nil,
    ) -> PullClassification {
        PullRules.evaluate(patch: patch, focus: focus, override: level) { try read($0) }
    }
}

extension PullFiles {
    func rulePatch(
        _ pin: PinnedPull,
        fileID: String,
        target: PullRead? = nil,
    ) throws -> PullPatch {
        guard let file = pin.diff.files.first(where: { $0.id == fileID })
        else { throw Access.missing }
        // Image presentation has a separate endpoint. Ordinary opaque blobs
        // also participate in path rules. A damaged text patch stays visible.
        if file.isImage || (file.additions == nil && file.deletions == nil &&
            [file.old, file.new].compactMap(\.self)
            .allSatisfy { ["100644", "100755"].contains($0.mode) })
        {
            return PullPatch(file: file, lines: [], issue: nil)
        }
        // The reader and the rule classifier often ask for this exact
        // text together. Keep the opaque placeholders above out of the cache.
        if let target, target.fileID == fileID {
            return try patch(pin, target: target, context: 3)
        }
        return try git.patch(diff: pin.diff, fileID: fileID)
    }
}

/// Yield the serial Git queue between files. A reader jumping ahead should
/// never wait for an entire preview. Keep both settings caches across yields.
private struct RuleScan: Sendable {
    var base: RuleTree
    var proposed: RuleTree
    var result = PullRulePreview()
}

extension Library {
    func preview(
        _ pin: PinnedPull,
        source: PullRepository,
        token: String?,
        candidate: [Data: CandidateRule]?,
    ) async throws -> PullRulePreview {
        let id = pin.metadata.summary.id
        var scan = try await checkedPull(id, source, token) { files in
            let base = RuleTree(git: files.git, commit: pin.diff.base)
            var proposed = RuleTree(
                git: files.git,
                commit: candidate == nil ? pin.diff.head : pin.diff.base,
                replacements: candidate ?? [:],
            )
            for path in candidate?.keys.map({ String(decoding: $0, as: UTF8.self) }) ?? [] {
                _ = try proposed.read(path)
            }
            return RuleScan(base: base, proposed: proposed)
        }
        for file in pin.diff.files {
            try Task.checkCancellation()
            let prior = scan
            scan = try await checkedPull(id, source, token) { files in
                var next = prior
                let patch = try files.rulePatch(pin, fileID: file.id)
                next.result.record(
                    file: file,
                    base: next.base.classify(patch, focus: pin.focus),
                    proposed: next.proposed.classify(patch, focus: pin.focus),
                )
                return next
            }
        }
        return scan.result
    }
}
