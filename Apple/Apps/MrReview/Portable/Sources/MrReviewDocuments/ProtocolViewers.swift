import Foundation
import MrReviewAPI

/// The host registers compiled readers. Repository settings can select one by
/// identifier but can never supply a loader or executable implementation.
public struct PullViewerRegistry: Sendable {
    public typealias Reader = @Sendable (
        PullViewerTarget,
        PullDiff,
        (PullSide, String) throws -> Data?
    ) throws -> PullViewerManifest
    let readers: [String: Reader]

    public init(readers: [String: Reader]) {
        self.readers = readers
    }

    public static let builtIn = Self(readers: ["tla": ProtocolViewers.protocolManifest])
}

/// Instantiated by the host for a pinned comparison. The reader supplies the
/// pinned base settings, or the explicitly selected preview of those settings.
public enum ProtocolViewers {
    public static func discover(
        diff: PullDiff,
        temporaryProtocolRules: Bool = false,
        registry: PullViewerRegistry = .builtIn,
        read: (String) throws -> Data?,
    ) -> PullViewerIndex {
        var discovery = ViewerDiscovery(
            registered: Set(registry.readers.keys),
            temporaryProtocolRules: temporaryProtocolRules,
        )
        do {
            guard diff.files.count <= 8192 else {
                throw RuleFailure("Too many files to discover visualizations.")
            }
            for file in diff.files {
                try Task.checkCancellation()
                for blob in [file.old, file.new].compactMap(\.self) {
                    guard blob.mode == "100644" || blob.mode == "100755",
                          blob.rawPath.elementsEqual(blob.path.utf8),
                          safePath(blob.path)
                    else { continue }
                    try discovery.add(blob.path, fileID: file.id, read: read)
                }
            }
        } catch {
            var result = PullViewerIndex(targets: [], warnings: [String(describing: error)])
            result.protocolOverride = temporaryProtocolRules
            return result
        }
        return discovery.index
    }

    public static func manifest(
        target: PullViewerTarget,
        diff: PullDiff,
        registry: PullViewerRegistry = .builtIn,
        read: (PullSide, String) throws -> Data?,
    ) throws -> PullViewerManifest {
        guard let reader = registry.readers[target.viewer]
        else { throw RuleFailure("This viewer is unavailable.") }
        return try reader(target, diff, read)
    }

    fileprivate static func protocolManifest(
        target: PullViewerTarget,
        diff: PullDiff,
        read: (PullSide, String) throws -> Data?,
    ) throws -> PullViewerManifest {
        try render(target: target, diff: diff, personal: false, read: read)
    }

    public static func personalManifest(
        target: PullViewerTarget,
        diff: PullDiff,
        read: (PullSide, String) throws -> Data?,
    ) throws -> PullViewerManifest {
        try render(target: target, diff: diff, personal: true, read: read)
    }

    private static func render(
        target: PullViewerTarget,
        diff: PullDiff,
        personal: Bool,
        read: (PullSide, String) throws -> Data?,
    ) throws -> PullViewerManifest {
        guard target.viewer == "tla", safePath(target.path) else {
            throw RuleFailure("This visualization is unavailable.")
        }
        var before = ProtocolReader(side: .old, diff: diff, personal: personal)
        var after = ProtocolReader(side: .new, diff: diff, personal: personal)
        let old = try before.snapshot(target, read: read)
        let new = try after.snapshot(target, read: read)
        let changes = ProtocolComparison.changes(
            old: old,
            new: new,
            sources: before.sources + after.sources,
        )
        return PullViewerManifest(
            format: 1,
            viewer: target.viewer,
            comparison: diff.id,
            target: target,
            title: target.path.split(separator: "/").last.map(String.init) ?? target.path,
            summary: "Protocol source, configured checks and recorded runs at the selected revisions.",
            old: old,
            new: new,
            changes: changes,
            sources: before.sources + after.sources,
            warnings: before.warnings + after.warnings,
        )
    }

    static func safePath(_ path: String) -> Bool {
        guard !path.isEmpty, path.utf8.count <= 4096,
              path.utf8.allSatisfy({ $0 >= 32 && $0 != 127 }) else { return false }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        return parts.count <= 64 && parts.allSatisfy { !$0.isEmpty && $0 != "." && $0 != ".." }
    }
}

private struct ViewerDiscovery {
    struct Scope {
        let config: String
        let directory: String
        let rule: RuleConfiguration.Viewer
    }

    struct Candidate {
        let viewer: String
        let kind: PullViewerKind
        let path: String
        let rule: String
        var members: Set<String>
    }

    let registered: Set<String>
    private var inherited = [Data: [String: Scope]]()
    private var candidates = [String: Candidate]()
    private var seen = [Data: [String]]()
    private var warnings = Set<String>()
    private var memberships = 0
    private var configBytes = 0
    private var computeTime = Duration.zero

    let temporaryProtocolRules: Bool

    init(registered: Set<String>, temporaryProtocolRules: Bool) {
        self.registered = registered
        self.temporaryProtocolRules = temporaryProtocolRules
    }

    var index: PullViewerIndex {
        let targets = candidates.map { id, value in
            PullViewerTarget(
                id: id,
                viewer: value.viewer,
                kind: value.kind,
                path: value.path,
                rule: value.rule,
                fileIDs: value.members.sorted(),
            )
        }.sorted { ($0.path, $0.kind.rawValue, $0.viewer, $0.id) < (
            $1.path,
            $1.kind.rawValue,
            $1.viewer,
            $1.id
        ) }
        var result = PullViewerIndex(targets: targets, warnings: warnings.sorted())
        result.protocolOverride = temporaryProtocolRules
        return result
    }

    mutating func rules(
        _ directory: String,
        read: (String) throws -> Data?,
    ) throws -> [String: Scope] {
        let key = Data(directory.utf8)
        if let cached = inherited[key] {
            return cached
        }
        guard inherited.count < 4096
        else { throw RuleFailure("Too many visualization settings directories.") }
        var result: [String: Scope] = directory.isEmpty ? [:] : try rules(
            Self.parent(directory),
            read: read,
        )
        let name = directory.isEmpty ? ".mrreview/review.toml" : directory + "/.mrreview/review.toml"
        if directory.isEmpty, temporaryProtocolRules {
            let source = "Temporary PR override"
            let config = try RuleConfiguration(
                path: source,
                data: Data(Self.sample.utf8),
                budget: RuleBudget(),
            )
            for rule in config.viewers {
                result[rule.name] = Scope(config: source, directory: directory, rule: rule)
            }
        }
        if let data = try read(name) {
            configBytes += data.count
            guard configBytes <= 2 * 1024 * 1024
            else { throw RuleFailure("Too many visualization settings.") }
            let started = ContinuousClock.now
            let config = try RuleConfiguration(path: name, data: data, budget: RuleBudget())
            try account(started)
            for rule in config.viewers {
                if rule.selector == nil {
                    result.removeValue(forKey: rule.name)
                } else {
                    result[rule.name] = Scope(config: name, directory: directory, rule: rule)
                }
            }
        }
        inherited[key] = result
        return result
    }

    mutating func add(_ file: String, fileID: String, read: (String) throws -> Data?) throws {
        var path = file
        var kind = PullViewerKind.file
        while !path.isEmpty {
            let key = Data(([kind.rawValue, path].joined(separator: "\0")).utf8)
            let ids: [String]
            if let cached = seen[key] {
                ids = cached
            } else {
                let applicable = try rules(kind == .folder ? path : Self.parent(path), read: read)
                let started = ContinuousClock.now
                let budget = RuleBudget()
                var matched = Set<String>()
                for scope in applicable.values.sorted(by: { $0.rule.name < $1.rule.name }) {
                    guard let selector = scope.rule.selector,
                          selector.kind == kind else { continue }
                    let bytes = path.utf8.dropFirst(scope.directory.utf8.count)
                    let relative = String(decoding: bytes.drop(while: { $0 == 47 }), as: UTF8.self)
                    guard try selector.path.matches(relative, budget: budget) else { continue }
                    let source = "\(scope.rule.name) · \(scope.config):\(scope.rule.line)"
                    guard registered.contains(selector.viewer) else {
                        warnings.insert("Unavailable viewer \(selector.viewer) in \(source).")
                        continue
                    }
                    let id = Identity.key([selector.viewer, kind.rawValue, path])
                    if candidates[id] == nil {
                        guard candidates.count < 2048
                        else { throw RuleFailure("Too many visualization targets.") }
                        candidates[id] = Candidate(
                            viewer: selector.viewer,
                            kind: kind,
                            path: path,
                            rule: source,
                            members: [],
                        )
                    }
                    matched.insert(id)
                }
                try account(started)
                ids = matched.sorted()
                seen[key] = ids
            }
            for id in ids {
                if candidates[id]?.members.insert(fileID).inserted == true {
                    memberships += 1
                }
                guard memberships <= 32768
                else { throw RuleFailure("Too many visualization memberships.") }
            }
            path = Self.parent(path)
            kind = .folder
        }
    }

    /// Include all parsing and matching in the comparison budget while allowing
    /// the host to retrieve settings from slower pinned Git storage.
    private mutating func account(_ started: ContinuousClock.Instant) throws {
        computeTime += started.duration(to: .now)
        if computeTime >
            .seconds(2)
        {
            throw RuleFailure("Visualization discovery exceeded two seconds of computation.")
        }
    }

    /// The temporary viewer also opens comparisons from before the models moved.
    static let sample = #"""
    [[visualizations]]
    name = "Protocol folder"
    target = "folder"
    path = '^(Specifications/Where|Where/Specifications)/[^/]+$'
    viewer = "tla"

    [[visualizations]]
    name = "Protocol source"
    target = "file"
    path = '^(Specifications/Where|Where/Specifications)/[^/]+/([^/]+\.(tla|cfg)|manifest\.json)$'
    viewer = "tla"
    """#

    static func parent(_ path: String) -> String {
        path.lastIndex(of: "/").map { String(path[..<$0]) } ?? ""
    }
}
