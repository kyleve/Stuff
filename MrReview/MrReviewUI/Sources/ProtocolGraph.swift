import Foundation
import MrReviewAPI

/// The same union layout serves both Git sides and every step of a recording.
struct ProtocolGraph {
    struct Node: Encodable {
        var id: String
        var name: String
        var kind: String
        var sides: [String]
    }

    private struct Connection: Hashable {
        let from: String
        let to: String
    }

    struct Edge: Encodable {
        let sides: [String]
        let from: String
        let to: String
    }

    struct Diagram: Encodable {
        let nodes: [Node]
        let edges: [Edge]
    }

    let data: Data
    let partial: Bool
    let sourceByNode: [String: [PullViewerSource]]
    let nodeBySource: [String: String]

    init(_ manifest: PullViewerManifest) throws {
        var nodes: [Node] = []
        var memberships = [Connection: Set<PullSide>]()
        var references: [String: [PullViewerSource]] = [:]
        var matching: [String: String] = [:]
        var actualNodes: [String: String] = [:]
        var positions: [String: Int] = [:]
        let sources = Dictionary(
            manifest.sources.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first },
        )
        var statuses = [String: String]()
        for change in manifest.changes {
            for id in [change.oldID, change.newID].compactMap(\.self) {
                statuses[id] = change.status
                if change.status != "Uncertain" {
                    matching[id] = change.id
                }
            }
        }
        for (side, snapshot) in [(PullSide.old, manifest.old), (.new, manifest.new)] {
            guard let snapshot else { continue }
            var variables: [String: [String: String]] = [:]
            for node in snapshot.nodes {
                let id = matching[node.sourceID] ?? node.sourceID
                if node.kind == "Variable", let path = sources[node.sourceID]?.path {
                    variables[path, default: [:]][node.name] = id
                }
                if let position = positions[id] {
                    nodes[position].sides.append(side.rawValue)
                } else {
                    positions[id] = nodes.count
                    nodes.append(Node(
                        id: id,
                        name: node.name,
                        kind: [node.kind, statuses[node.sourceID]].compactMap(\.self)
                            .joined(separator: " · "),
                        sides: [side.rawValue],
                    ))
                }
                if let source = sources[node.sourceID] {
                    references[id, default: []].append(source)
                }
                actualNodes[node.sourceID] = id
            }
            for node in snapshot.nodes {
                let id = matching[node.sourceID] ?? node.sourceID
                guard let path = sources[node.sourceID]?.path else { continue }
                for name in node.reads {
                    if let variable = variables[path]?[name], variable != id {
                        memberships[Connection(from: variable, to: id), default: []].insert(side)
                    }
                }
                for name in node.writes {
                    if let variable = variables[path]?[name], variable != id {
                        memberships[Connection(from: id, to: variable), default: []].insert(side)
                    }
                }
            }
        }
        // The accessible native list retains every item. Limit automatic graph layout on a phone.
        let bounded = Array(nodes.prefix(64))
        let visible = Set(bounded.map(\.id))
        let displayedEdges = memberships.compactMap { connection, sides -> Edge? in
            guard visible.contains(connection.from),
                  visible.contains(connection.to) else { return nil }
            return Edge(
                sides: sides.map(\.rawValue).sorted(),
                from: connection.from,
                to: connection.to,
            )
        }
        .sorted { ($0.from, $0.to) < ($1.from, $1.to) }
        partial = nodes.count > bounded.count || displayedEdges.count > 128
        sourceByNode = references
        nodeBySource = actualNodes
        data = try JSONEncoder().encode(Diagram(
            nodes: bounded,
            edges: Array(displayedEdges.prefix(128)),
        ))
    }
}
