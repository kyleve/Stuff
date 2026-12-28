import MrReviewAPI
import SwiftUI

struct ProtocolSnapshotSection: View {
    let snapshot: PullProtocolSnapshot
    let side: PullSide
    let manifest: PullViewerManifest
    let choose: (PullViewerSource) -> Void
    let play: (ProtocolRun, String) -> Void

    @Environment(\.reviewStyle) private var style

    var body: some View {
        Section((side == .old ? "Before · " : "After · ") + String(snapshot.revision.prefix(8))) {
            DisclosureGroup("Protocol · \(snapshot.nodes.count) items") {
                ForEach(snapshot.nodes, id: \.id) { node in
                    DisclosureGroup(node.name) {
                        Text(verbatim: node.kind).font(ReviewFont.caption)
                        Text(verbatim: node.detail).font(style.reader.code)
                        if !node.reads
                            .isEmpty
                        {
                            Text("Reads " + node.reads.joined(separator: ", "))
                        }
                        if !node.writes
                            .isEmpty
                        {
                            Text("Writes " + node.writes.joined(separator: ", "))
                        }
                        sourceButton(node.sourceID)
                    }
                }
            }
            DisclosureGroup("Cases · \(snapshot.cases.count)") {
                ForEach(snapshot.cases, id: \.name) { item in
                    DisclosureGroup(item.name) {
                        Text(verbatim: "Expected · " + item.expectation)
                        Text(verbatim: item.settings).font(style.reader.code)
                        if let id = item.sourceID {
                            sourceButton(id)
                        }
                    }
                }
            }
            DisclosureGroup("Inputs · \(snapshot.inputs.count)") {
                ForEach(snapshot.inputs, id: \.path) { input in
                    VStack(alignment: .leading) {
                        Text(verbatim: input.path)
                        Text(verbatim: input.role + " · " + String(input.digest.prefix(12)))
                            .font(ReviewFont.caption)
                        sourceButton(input.sourceID)
                    }
                }
            }
            RunList(revision: snapshot.revision, evidence: manifest.evidence, play: play)
        }
    }

    @ViewBuilder private func sourceButton(_ id: String) -> some View {
        if let source = manifest.sources.first(where: { $0.id == id }) {
            Button("Inspect source") { choose(source) }
        }
    }
}

private struct RunList: View {
    let revision: String
    let evidence: [ProtocolEvidence]
    let play: (ProtocolRun, String) -> Void

    var body: some View {
        let verified = evidence.filter { $0.revision == revision }
        if verified.isEmpty {
            Text("No matching run").foregroundStyle(.secondary)
        } else {
            ForEach(Array(verified.enumerated()), id: \.offset) { _, proof in
                DisclosureGroup("Recorded results · " + proof
                    .module + (proof.complete ? "" : " · Incomplete"))
                {
                    if !proof
                        .complete
                    {
                        Text(
                            "This report includes only the cases recorded before the run ended.",
                        )
                    }

                    ForEach(proof.tools.keys.sorted(), id: \.self) { key in
                        LabeledContent(key, value: proof.tools[key] ?? "")
                    }
                    ForEach(proof.cases, id: \.name) { run in
                        VStack(alignment: .leading) {
                            Text(verbatim: run.name + " · " + outcome(run))
                            Text("Expected " + run
                                .expected +
                                (run.matchedExpectation ? " · matched" : " · differed"))
                                .font(ReviewFont.caption)
                            if let property = run.property {
                                Text(verbatim: property)
                            }
                            if let detail = run.detail {
                                Text(verbatim: detail)
                            }
                            if let generated = run.generated, let distinct = run.distinct {
                                Text("\(generated) states · \(distinct) distinct")
                                    .font(ReviewFont.caption)
                            }
                            if let depth = run
                                .depth
                            {
                                Text("Depth \(depth)").font(ReviewFont.caption)
                            }
                            if let excerpt = run
                                .excerpt
                            {
                                DisclosureGroup("Recorded excerpt") {
                                    Text(verbatim: excerpt).textSelection(.enabled)
                                }
                            }
                            if run.steps.isEmpty {
                                Text("No execution recorded").font(ReviewFont.caption)
                            } else {
                                Button("Watch execution · \(run.steps.count) states") { play(
                                    run,
                                    revision,
                                ) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func outcome(_ run: ProtocolRun) -> String {
        switch run.outcome {
            case "boundedPass": "Passed within bounds"
            case "violation": "Property violated"
            case "witness": "Witness"
            case "inconclusive": "Inconclusive"
            default: run.outcome
        }
    }
}
