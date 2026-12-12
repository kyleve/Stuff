import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

@Test func permissionStepWritesTheOuterVariableAndReadsItsIndexes() throws {
    let source = """
    ---- MODULE Permissions ----
    (* --algorithm Permissions {
    variables taskPhase = <<>>,
              next = <<>>,
              table = <<>>,
              field = 0;
    process (Worker = 1) {
    Receive:
        taskPhase[next[2]] := "done" ||
        table[next[1]][2].field := "waiting";
    }
    } *)
    ====
    """
    let outline = ProtocolOutline(source.components(separatedBy: "\n"))
    let step = try #require(outline.entries.first { $0.name == "Receive" })
    #expect(step.writes == ["table", "taskPhase"])
    #expect(step.reads == ["next"])
}

@Test func configurationViewShowsOnlyManifestCasesThatUseTheSelectedFile() throws {
    let path = "Models/Traffic/Current.cfg"
    let blob = PullBlob(path: path, mode: "100644", oid: "config")
    let file = PullFile(id: "file", status: "M", old: blob, new: blob, additions: 1, deletions: 1)
    let diff = PullDiff(
        id: "comparison",
        base: "base",
        mergeBase: "before",
        head: "after",
        files: [file],
    )
    let target = PullViewerTarget(
        id: "config",
        viewer: "tla",
        kind: .file,
        path: path,
        rule: "test",
        fileIDs: [file.id],
    )
    let manifest = """
    {"module":"Traffic.tla","cases":[
        {"name":"current","config":"Current.cfg","expect":"pass"},
        {"name":"another-current","config":"Current.cfg","expect":"fail"},
        {"name":"broken","config":"Broken.cfg","expect":"fail"}
    ]}
    """
    let model = try ProtocolViewers.manifest(target: target, diff: diff) { _, requested in
        switch requested {
            case "Models/Traffic/manifest.json": return Data(manifest.utf8)
            case "Models/Traffic/Traffic.tla": return Data(
                    "---- MODULE Traffic ----\nInit == TRUE\n===="
                        .utf8,
                )
            case path: return Data("SPECIFICATION Spec".utf8)
            case "Models/Traffic/Broken.cfg": Issue
            .record("The file viewer read a different case."); return nil
            default: return nil
        }
    }
    #expect(model.old?.cases.map(\.name) == ["current", "another-current"])
    #expect(model.new?.cases.map(\.name) == ["current", "another-current"])
    #expect(model.new?.inputs.contains { $0.path == "Models/Traffic/Traffic.tla" } == true)
}
