import SwiftUI

extension EnvironmentValues {
    @Entry var conversationFont: Font?
    @Entry var reviewMarkdownLinks: ReviewMarkdown.Links = .web
}

func readingFont(_ font: Font, intent: InlinePresentationIntent?) -> Font {
    guard let intent else { return font }
    var face = font
    if intent.contains(.code) {
        face = face.monospaced()
    }
    if intent.contains(.stronglyEmphasized) {
        face = face.bold()
    }
    if intent.contains(.emphasized) {
        face = face.italic()
    }
    return face
}

func readingText(_ text: AttributedString, font: Font) -> some View {
    var styled = text
    for (intent, range) in text.runs[\.inlinePresentationIntent] {
        styled[range].font = readingFont(font, intent: intent)
    }
    return ReadingText(styled: styled)
}

private struct ReadingText: View {
    let styled: AttributedString
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let url = styled.link {
            // A whole linked heading or table cell is a single native link target.
            Button { openURL(url) } label: { Text(linkLabel).foregroundStyle(.tint) }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isLink)
                .accessibilityRemoveTraits(.isButton)
        } else {
            let inline = absoluteLinks
            if inline.originals.isEmpty {
                Text(styled)
            } else {
                Text(inline.text)
                    .environment(\.openURL, OpenURLAction { url in
                        openURL(inline.originals[url] ?? url)
                        return .handled
                    })
            }
        }
    }

    private var linkLabel: AttributedString {
        var label = styled
        label.link = nil
        return label
    }

    /// Native text needs absolute link attributes. Keep logical Markdown paths local
    /// to this view so its reader can resolve them against the right revision.
    private var absoluteLinks: (text: AttributedString, originals: [URL: URL]) {
        var text = styled
        var originals: [URL: URL] = [:]
        for (url, range) in styled.runs[\.link] {
            guard let url, url.scheme == nil else { continue }
            let token = URL(string: "mrreview-link://inline/\(originals.count)")!
            text[range].link = token
            originals[token] = url
        }
        return (text, originals)
    }
}

/// The preview and the reusable diff header belong to one open review.
/// Neither a finished download nor recycling the header should undo a collapse.
@MainActor @Observable
final class ReviewProseState {
    var expanded = true
    var showingSource = false
}

struct ReviewProse: View {
    let source: String
    var disclosure: ReviewProseState?
    @Environment(\.reviewMarkdownLinks) private var links
    @Environment(\.reviewStyle) private var style
    @State private var local = ReviewProseState()
    @Environment(\.conversationFont) private var conversationFont

    var body: some View {
        let state = disclosure ?? local
        let document = ReviewMarkdown(source, links: links)
        let canCollapse = disclosure != nil &&
            (source.count > 140 || source.contains(where: \.isNewline))
        let spacing = conversationFont == nil ? style.reader.spacing : style.conversation
            .blockSpacing
        VStack(alignment: .leading, spacing: spacing) {
            if canCollapse {
                // Keep the shortcut to the diff within reach even on a long PR.
                ProseControls(state: state, canCollapse: true)
            }
            if state.showingSource {
                Text(verbatim: source).font(style.reader.code).textSelection(.enabled)
            } else {
                ReviewProseBlocks(
                    document: document,
                    compact: canCollapse && !state.expanded,
                    isPullDescription: disclosure != nil,
                )
            }
            if !canCollapse, document.transformed || state.showingSource {
                ProseControls(state: state, canCollapse: false)
            }
        }
        .frame(maxWidth: style.reader.width, alignment: .leading)
    }
}

private struct ProseControls: View {
    let state: ReviewProseState
    let canCollapse: Bool

    var body: some View {
        HStack {
            if canCollapse, !state.showingSource {
                Button(state.expanded ? "Show less" : "Full description") {
                    state.expanded.toggle()
                }
                .diffPill()
            }
            Button(state.showingSource ? "Show formatted" : "Markdown source") {
                state.showingSource.toggle()
            }
            .font(ReviewFont.caption).buttonStyle(.borderless)
        }
    }
}

struct ReviewExcerpt: View {
    let source: String
    var navigationLabel = false
    @Environment(\.conversationFont) private var conversationFont
    @Environment(\.reviewMarkdownLinks) private var links
    @Environment(\.reviewStyle) private var style

    var body: some View {
        var text = ReviewMarkdown(source, links: links).excerpt
        // The entire navigation row opens its detail, where individual links can be followed.
        if navigationLabel {
            text.link = nil
        }
        return readingText(text, font: conversationFont ?? style.reader.body)
            .lineSpacing(conversationFont == nil ? style.reader.lineSpacing : style.conversation
                .lineSpacing)
            .frame(maxWidth: style.reader.width, alignment: .leading)
    }
}

#if DEBUG
    #Preview("Pull request description") {
        ScrollView {
            ReviewProse(source: """
            ## A quieter inbox

            Keep **saved reviews** visible while the mini checks `main`.

            | Device | Result |
            | --- | --- |
            | Mac | Passed |
            | iPhone | Passed |

            > Open the [review](https://github.com/kyleve/Stuff) to try it.
            """, disclosure: .init()).padding()
        }.reviewRoot()
    }
#endif
