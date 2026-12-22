import Foundation
import MrReviewAPI
import MrReviewDocuments
import Testing

private let folder = "Where/Specifications/Example"
private let rootRules = ".mrreview/review.toml"

private func exampleFile(_ name: String, old: String? = nil, new: String? = nil) -> PullFile {
    func blob(_ path: String) -> PullBlob {
        .init(path: path, mode: "100644", oid: "blob-\(path)")
    }
    return PullFile(
        id: name,
        status: old == new ? "M" : "R",
        old: old.map(blob),
        new: new.map(blob),
        additions: 1,
        deletions: 1,
    )
}

private func comparison(_ files: [PullFile]) -> PullDiff {
    .init(id: "comparison", base: "base-tip", mergeBase: "old-side", head: "new-side", files: files)
}

private let configuration = """
[[visualizations]]
name = "Protocol folder"
target = "folder"
path = '^Where/Specifications/[^/]+$'
viewer = "tla"

[[visualizations]]
name = "Protocol file"
target = "file"
path = '\\.tla$'
viewer = "tla"
"""

@Test func visualizationsDiscoverBothSidesOnceAndHonorNestedReplacement() throws {
    let source = folder + "/Module.tla"
    let old = "Where/Specifications/Old/Module.tla"
    let diff = comparison([
        exampleFile("module", old: old, new: source),
        exampleFile("case", old: folder + "/B.cfg", new: folder + "/B.cfg"),
    ])
    let nested = """
    [[visualizations]]
    name = "Protocol folder"
    enabled = false
    [[visualizations]]
    name = "Local folder"
    target = "folder"
    path = '^$'
    viewer = "tla"
    """
    let settings = [rootRules: configuration, folder + "/" + rootRules: nested]
    let index = ProtocolViewers.discover(diff: diff) { settings[$0].map { Data($0.utf8) } }
    #expect(index.warnings.isEmpty)
    let matched = try #require(index.targets.first { $0.path == folder })
    #expect(matched.fileIDs == ["case", "module"])
    #expect(matched.rule.contains("Local folder"))
    #expect(index.targets.count { $0.path == folder } == 1)
    #expect(index.targets
        .contains { $0.path == "Where/Specifications/Old" && $0.fileIDs == ["module"] })
    #expect(index.targets.contains { $0.path == source && $0.kind == .file })
    #expect(index.targets.contains { $0.path == old && $0.kind == .file })
    #expect(!index.protocolOverride)
}

@Test(arguments: [folder, "Specifications/Where/Example"])
func historicalModelsNeedExplicitViewerSettings(folder: String) {
    let path = folder + "/M.tla"
    let diff = comparison([exampleFile("file", old: path, new: path)])
    let ordinary = ProtocolViewers.discover(diff: diff) { _ in nil }
    #expect(ordinary.targets.isEmpty)
    let override = ProtocolViewers.discover(diff: diff, temporaryProtocolRules: true) { _ in nil }
    #expect(override.protocolOverride)
    #expect(Set(override.targets.map(\.kind)) == [.file, .folder])
    let disable = "[[visualizations]]\nname='Protocol source'\nenabled=false\n"
    let limited = ProtocolViewers.discover(diff: diff, temporaryProtocolRules: true) {
        $0 == rootRules ? Data(disable.utf8) : nil
    }
    #expect(limited.targets.map(\.kind) == [.folder])
    let unsupported = configuration.replacingOccurrences(of: "\"tla\"", with: "\"other\"")
    let unavailable = ProtocolViewers
        .discover(diff: diff) { $0 == rootRules ? Data(unsupported.utf8) : nil }
    #expect(unavailable.targets.isEmpty)
    #expect(unavailable.warnings.contains { $0.contains("Unavailable viewer other") })
}

@Test func sourceComparisonKeepsCaseContextAndUncertainRewrites() throws {
    let path = folder + "/Model.tla"
    let diff = comparison([exampleFile("module", old: path, new: path)])
    let index = ProtocolViewers.discover(diff: diff, temporaryProtocolRules: true) { _ in nil }
    let target = try #require(index.targets.first { $0.kind == .folder })
    let raw = """
    ---- MODULE Model ----
    EXTENDS Naturals
    VARIABLE x
    Init == x = 0
    Respond(i) ==
        /\\ x = 0
        /\\ x' = i
    ====
    """
    let algorithm = """
    ---- MODULE Model ----
    EXTENDS Naturals
    (* --algorithm Example {
    variable x = 0;
    fair process (Worker = 0) {
    RespondStep:
        x := 1;
    }
    } *)
    \\* BEGIN TRANSLATION
    PayloadForgery == TRUE
    \\* END TRANSLATION
    (* Hidden == TRUE *)
    ====
    """
    let manifest = #"{"module":"Model.tla","cases":[{"name":"current","config":"Current.cfg","expect":"pass"}]}"#
    let translatedManifest = manifest.replacingOccurrences(
        of: "{\"module\"",
        with: "{\"source\":\"pluscal\",\"module\"",
    )
    let config = "SPECIFICATION Spec\nINVARIANT Consistent"
    let view = try ProtocolViewers.manifest(target: target, diff: diff) { side, member in
        if member == path {
            return Data((side == .old ? raw : algorithm).utf8)
        }
        if member == folder +
            "/manifest.json"
        {
            return Data((side == .old ? manifest : translatedManifest).utf8)
        }
        if member == folder + "/Current.cfg" {
            return Data(config.utf8)
        }
        return nil
    }
    #expect(view.old?.revision == diff.mergeBase)
    #expect(view.new?.revision == diff.head)
    let action = try #require(view.changes.first { $0.label == "RespondStep" })
    #expect(action.status == "Uncertain")
    let old = try #require(view.sources.first { $0.id == action.oldID })
    let new = try #require(view.sources.first { $0.id == action.newID })
    #expect(old.lines == 5 ... 7)
    #expect(new.lines?.lowerBound == 6)
    #expect(new.text.contains("x := 1;"))
    #expect(new.fileID == "module")
    let step = try #require(view.new?.nodes.first { $0.name == "RespondStep" })
    #expect(step.writes == ["x"])
    #expect(view.new?.nodes
        .contains { $0.name == "PayloadForgery" || $0.name == "Hidden" } == false)
    let item = try #require(view.new?.cases.first)
    #expect(item.settings == config)
    #expect(item.expectation == "pass")
    let context = try #require(view.sources.first { $0.id == item.sourceID })
    #expect(context.fileID == nil)
    #expect(context.path == folder + "/Current.cfg")
    #expect(view.evidence.isEmpty)
}

@Test func unsafeManifestMembersStayOutsideBothReadSets() throws {
    let path = folder + "/manifest.json"
    let diff = comparison([exampleFile("manifest", new: path)])
    let index = ProtocolViewers.discover(diff: diff, temporaryProtocolRules: true) { _ in nil }
    let target = try #require(index.targets.first { $0.kind == .folder })
    var paths = [String]()
    let view = try ProtocolViewers.manifest(target: target, diff: diff) { side, member in
        guard side == .new else { return nil }
        paths.append(member)
        if member == path {
            return Data(#"{"module":"../External.tla","cases":[]}"#.utf8)
        }
        return nil
    }
    #expect(view.old == nil)
    #expect(view.warnings.contains { $0.contains("Unsupported manifest") })
    #expect(!paths.contains { $0.contains("..") })
}

@Test func installedReaderCanReuseDiscoveryAndManifestWithoutProtocolContents() throws {
    let config = configuration.replacingOccurrences(of: "\"tla\"", with: "\"fixture\"")
    let diff = comparison([exampleFile("module", new: folder + "/Other.tla")])
    let registry = PullViewerRegistry(readers: ["fixture": { target, diff, _ in
        PullViewerManifest(
            format: 1,
            viewer: target.viewer,
            comparison: diff.id,
            target: target,
            title: "JSON keys",
            summary: "Two keys changed.",
            old: nil,
            new: nil,
            changes: [],
            sources: [],
            warnings: [],
        )
    }])
    let index = ProtocolViewers
        .discover(diff: diff, registry: registry) { $0 == rootRules ? Data(config.utf8) : nil }
    let target = try #require(index.targets.first)
    let view = try ProtocolViewers
        .manifest(target: target, diff: diff, registry: registry) { _, _ in
            Issue.record("Unexpected protocol input read")
            return nil
        }
    #expect(view.viewer == "fixture")
    #expect(view.title == "JSON keys")
    #expect(view.old == nil)
    #expect(view.new == nil)
}

@Test func personalFolderReadsUnchangedContextAndKeepsSourceReadOnly() throws {
    let diff = comparison([])
    let target = PullViewerTarget(
        id: "target",
        viewer: "tla",
        kind: .folder,
        path: folder,
        rule: "Example",
        fileIDs: [],
    )
    let manifest = #"{"module":"M.tla","cases":[]}"#
    let reader = try ProtocolViewers.personalManifest(target: target, diff: diff) { _, path in
        if path == folder + "/manifest.json" {
            return Data(manifest.utf8)
        }
        if path == folder + "/M.tla" {
            return Data("VARIABLES x, x\nInit == x = 0\n".utf8)
        }
        return nil
    }
    #expect(reader.old?.revision == diff.mergeBase)
    #expect(reader.new?.revision == diff.head)
    #expect(!reader.sources.isEmpty)
    #expect(reader.sources.allSatisfy { $0.fileID == nil })
    #expect(Set(reader.sources.map(\.id)).count == reader.sources.count)
    let newNodes = try #require(reader.new?.nodes)
    #expect(Set(newNodes.map(\.id)).count == newNodes.count)
}

@Test func sourceExcerptEndsBeforeBareVariableDeclaration() throws {
    let path = folder + "/Model.tla"
    let diff = comparison([exampleFile("module", old: path, new: path)])
    let index = ProtocolViewers.discover(diff: diff, temporaryProtocolRules: true) { _ in nil }
    let target = try #require(index.targets.first { $0.kind == .file })
    let body = """
    ---- MODULE Model ----
    Phases == {"first",
               "second"}

    VARIABLES
        next,
        pending
    Init == next = "first"
    ====
    """
    let view = try ProtocolViewers.manifest(target: target, diff: diff) { _, member in
        member == path ? Data(body.utf8) : nil
    }
    let node = try #require(view.old?.nodes.first { $0.name == "Phases" })
    let source = try #require(view.sources.first { $0.id == node.id })
    #expect(source.lines == 2 ... 3)
    #expect(!source.text.contains("VARIABLES"))
    #expect(node.reads.isEmpty)
    #expect(view.old?.nodes.contains { $0.name == "pending" && $0.kind == "Variable" } == true)
}
