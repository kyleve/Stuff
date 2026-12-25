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

@Test(arguments: [false, true])
func compatibilityPublicationTracksVariablesAcrossMultilineInitializers(
    inlineDeclaration: Bool,
) throws {
    // Reduced from Specifications/Where/CompatibilityPublication/CompatibilityPublication.tla.
    let source = #"""
    (* --algorithm CompatibilityPublicationAlgorithm {
    variables server = [a \in Accounts |-> InitialServer],
              account = [d \in Devices |-> InitialAccount], epoch = [d \in Devices |-> 0],
              receipt = [d \in Devices |-> IF InitialReceipts[d] = 0 THEN EmptyReceipt
                          ELSE Receipt(InitialReceiptAccount, InitialReceipts[d], TRUE)],
              known = [d \in Devices |-> 1], state = [d \in Devices |-> "checking"],
              refreshes = [d \in Devices |-> 0], phase = [d \in Devices |-> "idle"],
              attempt = [d \in Devices |-> 0], capturedEpoch = [d \in Devices |-> 0];
    process (Begin \in {<<"Begin", d>> : d \in Devices}) {
    BeginStep:
        refreshes[d] := refreshes[d] + 1 || capturedEpoch[d] := epoch[d] ||
        known[d] := Max(known[d], receipt[d].version) ||
        phase[d] := IF reject THEN "done" ELSE "account" ||
        state[d] := IF reject THEN "blocked" ELSE state[d];
    }
    } *)
    """#
    let model = inlineDeclaration
        ? source.replacingOccurrences(of: "{\nvariables", with: "{ variables") : source
    let outline = ProtocolOutline(model.components(separatedBy: "\n"))
    let variables = outline.entries.filter { $0.kind == "Variable" }
    #expect(variables.map(\.name) == [
        "server",
        "account",
        "epoch",
        "receipt",
        "known",
        "state",
        "refreshes",
        "phase",
        "attempt",
        "capturedEpoch",
    ])
    #expect(variables.first?.start == (inlineDeclaration ? 1 : 2))
    #expect(variables.first { $0.name == "phase" }?.start == (inlineDeclaration ? 6 : 7))
    let step = try #require(outline.entries.first { $0.name == "BeginStep" })
    #expect(step.writes == ["capturedEpoch", "known", "phase", "refreshes", "state"])
    #expect(step.reads == ["epoch", "known", "receipt", "refreshes", "state"])
    #expect(!outline.partial)
}

@Test func plusCalInitializersCanEndOnPunctuationOnlyLines() {
    let outline = ProtocolOutline([
        "(* --algorithm Example {",
        "variables x = <<one, {two, three}",
        ">>,",
        "y = Call(one, two)",
        ";",
        "} *)",
    ])
    #expect(outline.entries.map(\.name) == ["x", "y"])
    #expect(!outline.partial)
    #expect(ProtocolOutline(["(* --algorithm Example {", "variables x = <<one;", "} *)"]).partial)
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
