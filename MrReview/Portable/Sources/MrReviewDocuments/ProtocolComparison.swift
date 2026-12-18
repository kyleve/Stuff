import Foundation
import MrReviewAPI

enum ProtocolComparison {
    private struct Item {
        let label: String
        let kind: String
        let key: String
        let sourceID: String?
        let digest: String
    }

    static func changes(
        old: PullProtocolSnapshot?,
        new: PullProtocolSnapshot?,
        sources: [PullViewerSource],
    ) -> [PullViewerChange] {
        let paths = Dictionary(
            sources.map { ($0.id, $0.path) },
            uniquingKeysWith: { first, _ in first },
        )
        let before = items(old, paths: paths)
        let after = items(new, paths: paths)
        let oldKeys = Dictionary(grouping: before.indices, by: { before[$0].key })
        let newKeys = Dictionary(grouping: after.indices, by: { after[$0].key })
        var used = Set<Int>()
        var result = [PullViewerChange]()
        for (i, previous) in before.enumerated() {
            let matches = newKeys[previous.key] ?? []
            if oldKeys[previous.key]?.count == 1, matches.count == 1, let index = matches.first {
                let current = after[index]
                used.insert(index)
                // A similarly named raw action and translated PlusCal label
                // can help a reviewer find a rewrite, but names do not establish
                // that the atomic transition has the same semantics.
                let status = previous.kind != current.kind || previous.sourceID == nil || current
                    .sourceID == nil ? "Uncertain" :
                    (previous.digest == current.digest ? "Unchanged" : "Changed")
                result.append(change(previous, current, status, i))
            } else {
                result.append(change(previous, nil, matches.isEmpty ? "Removed" : "Uncertain", i))
            }
        }
        for (i, current) in after.enumerated() where !used.contains(i) {
            result.append(change(
                nil,
                current,
                oldKeys[current.key] == nil ? "Added" : "Uncertain",
                i,
            ))
        }
        return result
    }

    private static func items(
        _ snapshot: PullProtocolSnapshot?,
        paths: [String: String],
    ) -> [Item] {
        guard let snapshot else { return [] }
        let nodes = snapshot.nodes.map { node in
            let isAction = ["Action", "Atomic step"].contains(node.kind)
            let name = node.kind == "Atomic step" && node.name
                .hasSuffix("Step") ? String(node.name.dropLast(4)) : node.name
            // Keep ambiguous duplicate names across modules separate.
            let key = Identity.key([
                paths[node.sourceID] ?? "",
                isAction ? "Action" : node.kind,
                name,
            ])
            return Item(
                label: node.name,
                kind: node.kind,
                key: key,
                sourceID: node.sourceID,
                digest: node.bodyDigest,
            )
        }
        let digests = Dictionary(
            snapshot.inputs.map { ($0.sourceID, $0.digest) },
            uniquingKeysWith: { first, _ in first },
        )
        let cases = snapshot.cases.map { value in
            Item(
                label: value.name,
                kind: "Case",
                key: Identity.key(["Case", value.name]),
                sourceID: value.sourceID,
                digest: Identity.key([
                    value.expectation,
                    value.sourceID.flatMap { digests[$0] } ?? value.settings,
                ]),
            )
        }
        return nodes + cases
    }

    private static func change(
        _ old: Item?,
        _ new: Item?,
        _ status: String,
        _ ordinal: Int,
    ) -> PullViewerChange {
        let label = new?.label ?? old?.label ?? ""
        return .init(
            id: Identity.key([old?.sourceID ?? "", new?.sourceID ?? "", label, String(ordinal)]),
            label: label,
            status: status,
            oldID: old?.sourceID,
            newID: new?.sourceID,
        )
    }
}
