import OSLog
import SFSafeSymbols
import SwiftUI

extension EnvironmentValues {
    /// Inline diff cells and other message surfaces keep the original links.
    /// Only a discussion scroll view can opt into fetching visible previews.
    @Entry var allowsGitHubPreviews = false
}

extension MrReviewStylesheet {
    struct GitHubGalleryStyle: Equatable {
        var columns = 2
        var gap: CGFloat = 12
        var aspect: CGFloat = 8 / 9
        var maximumHeight: CGFloat = 320
        var imageInset: CGFloat = 6
        var radius: CGFloat = 9
    }
}

struct GitHubGallery: View {
    let images: [GitHubMarkup.Image]
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let gallery = style.gallery
        let column = GridItem(.flexible(minimum: 0), spacing: gallery.gap, alignment: .topLeading)
        let columns = Array(repeating: column, count: images.count == 1 ? 1 : gallery.columns)
        LazyVGrid(columns: columns, spacing: gallery.gap) {
            // A message can repeat the same screenshot. Bind the loaded pixels to
            // the actual attachment even if an edit replaces it at the same index.
            ForEach(images.indices, id: \.self) { index in
                GitHubGalleryItem(item: images[index]).id(images[index])
            }
        }
    }
}

private struct GitHubGalleryItem: View {
    @Environment(\.allowsGitHubPreviews) private var previews
    let item: GitHubMarkup.Image
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.detailSpacing) {
            if previews, let source = item.source, GitHubImageLoader.supports(source) {
                GitHubImagePreview(url: source, label: item.label)
            }
            GitHubImageCaption(item: item)
        }
        .font(style.conversation.metadata)
        .foregroundStyle(style.conversation.metadataColor)
        .multilineTextAlignment(.leading)
    }
}

private struct GitHubImageCaption: View {
    let item: GitHubMarkup.Image
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if let destination = [item.link, item.source].compactMap(\.self)
            .first(where: MarkdownTarget.isWeb)
        {
            Link(destination: destination) {
                Label(item.label, systemSymbol: .arrowUpRight)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: style.conversation.target,
                        alignment: .topLeading,
                    )
                    .contentShape(.rect)
            }
            .accessibilityHint("Opens the original link")
        } else {
            Text(verbatim: item.label)
        }
    }
}

private struct GitHubImagePreview: View {
    let url: URL
    let label: String
    @Environment(\.reviewStyle) private var style
    @Environment(\.gitHubImageLoader) private var loader
    @Environment(\.isEnabled) private var enabled
    @Environment(\.scenePhase) private var scene
    @State private var visible = false
    @State private var result: Result<UIImage, any Error>?

    var body: some View {
        let gallery = style.gallery
        let read = visible && enabled && scene == .active
        let current = result ?? loader.cachedImage(at: url).map { .success($0) }
        Color.clear.aspectRatio(gallery.aspect, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: gallery.maximumHeight)
            .background(style.conversation.fill, in: .rect(cornerRadius: gallery.radius))
            .overlay {
                GitHubImageContent(result: current, label: label)
            }
            .onScrollVisibilityChange(threshold: 0.01) { visible = $0 }
            .reviewRead(id: read) {
                if !visible {
                    result = nil
                } else if read, current == nil {
                    await load()
                }
            }
    }

    private func load() async {
        do {
            let image = try await loader.load(url)
            try Task.checkCancellation()
            result = .success(image)
        } catch {
            guard !Task.isCancelled else { return }
            result = .failure(error)
            Logger(subsystem: "com.stuff.mrreview", category: "discussion")
                .warning("Screenshot preview unavailable: \(error, privacy: .private)")
        }
    }
}

private struct GitHubImageContent: View {
    let result: Result<UIImage, any Error>?
    let label: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        switch result {
            case let .success(image):
                GitHubImageButton(image: image, label: label)
            case .failure:
                Label("Preview unavailable", systemSymbol: .photo)
                    .padding(style.gallery.imageInset)
            case nil:
                ProgressView().accessibilityLabel("Loading \(label)")
        }
    }
}

private struct GitHubImageButton: View {
    let image: UIImage
    let label: String
    @Environment(\.reviewStyle) private var style
    @State private var zoom = false

    var body: some View {
        Button { zoom = true } label: {
            Image(uiImage: image).resizable().scaledToFit()
                .padding(style.gallery.imageInset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Enlarge \(label)")
        .sheet(isPresented: $zoom) { FigureDetail(image: image, caption: label) }
    }
}

#if DEBUG
    #Preview("GitHub screenshots") {
        ScrollView {
            GitHubGallery(images: [
                .init(
                    label: "Discussion",
                    source: URL(
                        string: "https://user-images.githubusercontent.com/1/discussion.png",
                    ),
                    link: nil,
                ),
                .init(
                    label: "Original on another site",
                    source: URL(string: "https://example.org/attachment.png"),
                    link: nil,
                ),
            ])
            .environment(\.allowsGitHubPreviews, true)
            .environment(
                \.gitHubImageLoader,
                GitHubImageFixture { _ in UIImage(systemSymbol: .photo) },
            )
            .padding()
        }.reviewRoot()
    }
#endif
