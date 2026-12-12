import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct ReviewFigure: View {
    let block: ReviewBlock
    let load: FigureLoader
    var canvas: CGSize?
    var reportSize: ((CGSize) -> Void)?
    @Environment(\.reviewStyle) private var style
    @State private var image: UIImage?
    @State private var failure: String?
    @State private var zoom = false
    @State private var retry = UUID()

    private var caption: String {
        if block.kind == .diagram {
            return "Mermaid diagram"
        }
        return block.text?.isEmpty == false ? block.text ?? "Figure" : "Figure"
    }

    var body: some View {
        VStack(alignment: .leading) {
            // Let the column width determine the footprint before the bytes
            // arrive. A diagram above the viewport cannot displace the text.
            Color.clear.aspectRatio(style.reader.figureAspect, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: style.reader.maxFigureHeight)
                .overlay { figure }
            Text(caption).font(ReviewFont.caption).foregroundStyle(.secondary)
            if image == nil, failure != nil {
                DisclosureGroup("Figure source") { CodeBlock(text: block.source) }
            } else if block.kind == .diagram {
                DisclosureGroup("Diagram source") { CodeBlock(text: block.text ?? block.source) }
            }
        }
        .task(id: retry) { await fetch() }
    }

    @ViewBuilder private var figure: some View {
        if let image {
            Button { zoom = true } label: {
                if let canvas, canvas.width > 0, canvas.height > 0 {
                    // Both sides use the same canvas. A smaller replacement
                    // should still look smaller when the columns stack.
                    GeometryReader { area in
                        let scale = min(
                            area.size.width / canvas.width,
                            area.size.height / canvas.height,
                        )
                        Image(uiImage: image).resizable()
                            .frame(
                                width: image.size.width * scale,
                                height: image.size.height * scale,
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .aspectRatio(canvas.width / canvas.height, contentMode: .fit)
                    .frame(maxHeight: style.reader.maxFigureHeight)
                } else {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxHeight: style.reader.maxFigureHeight)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Enlarge \(caption)")
            .sheet(isPresented: $zoom) { FigureDetail(image: image, caption: caption) }
        } else if let failure {
            VStack {
                Label(failure, systemSymbol: .exclamationmarkTriangle)
                if block.assetID != nil {
                    Button("Retry Figure") { retry = UUID() }
                }
            }
        } else {
            ProgressView("Loading figure")
        }
    }

    private func fetch() async {
        guard image == nil else { return }
        failure = nil
        do {
            guard let id = block.assetID else { throw ReviewClientError.unavailable }
            let bytes = try await load(id)
            try Task.checkCancellation()
            guard let value = UIImage(data: bytes)
            else { throw ReviewClientError.invalidResponse }
            reportSize?(value.size)
            image = value
        } catch {
            if !Task.isCancelled {
                failure = explanation(error)
            }
        }
    }
}

private struct FigureDetail: View {
    let image: UIImage
    let caption: String
    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            GeometryReader { area in
                ScrollView([.horizontal, .vertical]) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(
                            width: area.size.width * limited(scale * pinch),
                            height: area.size.height * limited(scale * pinch),
                        )
                        .accessibilityLabel(caption)
                        .gesture(MagnifyGesture()
                            .updating($pinch) { value, state, _ in state = value.magnification }
                            .onEnded { scale = limited(scale * $0.magnification) })
                }
            }
            .navigationTitle(caption)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Zoom Out", systemSymbol: .minusMagnifyingglass) {
                    scale = limited(scale / 2)
                }.keyboardShortcut("-")
                Button("Zoom In", systemSymbol: .plusMagnifyingglass) { scale = limited(scale * 2) }
                    .keyboardShortcut("+")
                Button("Done") { dismiss() }
            }
        }
    }

    private func limited(_ value: CGFloat) -> CGFloat {
        min(8, max(1, value))
    }
}
