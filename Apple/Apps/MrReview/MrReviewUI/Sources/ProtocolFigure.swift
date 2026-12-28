import MrReviewAPI
import SwiftUI

struct ProtocolFigure: View {
    let manifest: PullViewerManifest
    let graph: ProtocolGraph
    @Binding var side: ProtocolSide
    @Binding var selected: PullViewerSource?
    let active: String?
    let choose: (PullViewerSource) -> Void

    var body: some View {
        Section("Protocol map") {
            Picker("Source version", selection: $side) {
                ForEach(ProtocolSide.allCases, id: \.self) { Text($0.label).tag($0) }
            }.pickerStyle(.segmented)
            ProtocolCanvas(
                graph: graph,
                active: active ?? selected.flatMap { graph.nodeBySource[$0.id] },
                side: side,
                choose: choose,
            )
            if !manifest.changes.isEmpty {
                DisclosureGroup("Step changes") {
                    ForEach(manifest.changes, id: \.id) { change in
                        VStack(alignment: .leading) {
                            Text(verbatim: change.label)
                            Text(verbatim: change.status).font(ReviewFont.caption)
                            HStack {
                                ForEach(
                                    [change.oldID, change.newID].compactMap(\.self),
                                    id: \.self,
                                ) { id in
                                    if let src = manifest.sources.first(where: { $0.id == id }),
                                       side.includes(src.side)
                                    {
                                        Button(src.side == .old ? "Before" : "After") { choose(src)
                                        }
                                    }
                                }
                            }.buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
    }
}

enum ProtocolSide: String, CaseIterable {
    case old
    case both
    case new
    var label: String {
        switch self { case .old: "Before";case .both: "Compare";case .new: "After" }
    }

    func includes(_ value: PullSide) -> Bool {
        self == .both || rawValue == value.rawValue
    }
}
