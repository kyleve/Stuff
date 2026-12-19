import SwiftUI

struct GitHubMessageBody: View {
    let source: String
    @Environment(\.reviewMarkdownLinks) private var links
    @Environment(\.reviewStyle) private var style
    @State private var showingSource = false

    var body: some View {
        let markup = GitHubMarkup(source, links: links)
        if markup.text == source, markup.images.isEmpty {
            ReviewProse(source: source)
        } else {
            VStack(alignment: .leading, spacing: style.conversation.blockSpacing) {
                if showingSource {
                    Text(verbatim: source).font(style.reader.code).textSelection(.enabled)
                } else {
                    if !markup.text.isEmpty {
                        ReviewProseBlocks(
                            document: ReviewMarkdown(markup.text, links: links),
                            compact: false,
                        )
                    }
                    if !markup.images.isEmpty {
                        GitHubGallery(images: markup.images)
                    }
                }
                Button(showingSource ? "Show formatted" : "Show source") { showingSource.toggle() }
                    .font(ReviewFont.caption)
                    .buttonStyle(.borderless)
            }
        }
    }
}
