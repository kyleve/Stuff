import MrReviewAPI
import SwiftUI

struct ProtocolCanvas: View {
    let graph: ProtocolGraph
    let active: String?
    let side: ProtocolSide
    let choose: (PullViewerSource) -> Void
    @State private var renderError: String?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if !graph.sourceByNode.isEmpty, renderError == nil {
            ProtocolGraphView(
                graph: graph,
                selected: active,
                side: side.rawValue,
                choose: { node in
                    let references = graph.sourceByNode[node] ?? []
                    if let source = references
                        .first(where: { side.includes($0.side) })
                    {
                        choose(source)
                    }
                },
                failure: { renderError = explanation($0) },
            )
            .frame(height: style.reader.maxFigureHeight * 0.55)
            .accessibilityHidden(true)
            if graph
                .partial
            {
                Text("The map shows a selection. All available steps are listed below.")
            }
        } else if let renderError {
            Text(verbatim: "Map unavailable. " + renderError)
        }
    }
}
