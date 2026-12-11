import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@Test func graphKeepsPerSideMembershipWhenAnActionStopsReadingAVariable() throws {
    func source(_ side: PullSide, _ name: String) -> PullViewerSource {
        .init(
            id: side.rawValue + name,
            side: side,
            revision: side.rawValue,
            path: "M.tla",
            lines: 1 ... 1,
            fileID: "file",
            text: name,
        )
    }
    let sources = [PullSide.old, .new].flatMap { side in ["x", "Action"].map { source(side, $0) } }
    func snapshot(_ side: PullSide) -> PullProtocolSnapshot {
        let nodes = sources.filter { $0.side == side }.map { item in
            PullProtocolNode(
                id: item.id,
                name: item.text,
                kind: item.text == "x" ? "Variable" : "Action",
                detail: item.text,
                bodyDigest: "digest",
                sourceID: item.id,
                reads: item.text == "Action" && side == .old ? ["x"] : [],
                writes: [],
            )
        }
        return .init(revision: side.rawValue, inputs: [], nodes: nodes, cases: [])
    }
    let changes = ["x", "Action"].map { name in
        PullViewerChange(
            id: name,
            label: name,
            status: "Changed",
            oldID: source(.old, name).id,
            newID: source(.new, name).id,
        )
    }
    let target = PullViewerTarget(
        id: "tla",
        viewer: "tla",
        kind: .file,
        path: "M.tla",
        rule: "model",
        fileIDs: ["file"],
    )
    let manifest = PullViewerManifest(
        format: 1,
        viewer: "tla",
        comparison: "comparison",
        target: target,
        title: "Example",
        summary: "Read dependency removed",
        old: snapshot(.old),
        new: snapshot(.new),
        changes: changes,
        sources: sources,
        warnings: [],
    )
    struct Edge: Decodable { let from: String; let to: String; let sides: [String] }
    struct Scene: Decodable { let edges: [Edge] }
    let scene = try JSONDecoder().decode(Scene.self, from: ProtocolGraph(manifest).data)
    #expect(scene.edges.count == 1)
    let edge = try #require(scene.edges.first)
    #expect(edge.from == "x")
    #expect(edge.to == "Action")
    #expect(edge.sides == ["old"])
}
