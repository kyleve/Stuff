import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct ReviewFigure: View {
    let block: ReviewBlock
    let load: FigureLoader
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
            if let image {
                Button { zoom = true } label: {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxHeight: style.reader.maxFigureHeight)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Enlarge \(caption)")
                .sheet(isPresented: $zoom) { FigureDetail(image: image, caption: caption) }
            } else if let failure {
                Label(failure, systemSymbol: .exclamationmarkTriangle)
                if block.assetID != nil {
                    Button("Retry Figure") { retry = UUID() }
                }
            } else {
                ProgressView("Loading figure")
            }
            Text(caption).font(.caption).foregroundStyle(.secondary)
            if image == nil, failure != nil {
                CodeBlock(text: block.source)
            } else if block.kind == .diagram {
                DisclosureGroup("Diagram source") { CodeBlock(text: block.text ?? block.source) }
            }
        }
        .task(id: retry) {
            guard image == nil else { return }
            failure = nil
            do {
                guard let id = block.assetID else { throw ReviewClientError.unavailable }
                let bytes = try await load(id)
                try Task.checkCancellation()
                guard let value = UIImage(data: bytes)
                else { throw ReviewClientError.invalidResponse }
                image = value
            } catch {
                if !Task.isCancelled {
                    failure = explanation(error)
                }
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
