import SwiftUI

func readingText(_ text: AttributedString, font: Font) -> Text {
    var styled = text
    styled.font = font
    for (intent, range) in text.runs[\.inlinePresentationIntent] {
        guard let intent else { continue }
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
        styled[range].font = face
    }
    return Text(styled)
}

struct ReviewProse: View {
    let source: String
    let collapsible: Bool
    @Environment(\.reviewStyle) private var style
    @State private var expanded = false
    @State private var showingSource = false

    var body: some View {
        let document = ReviewMarkdown(source)
        let canCollapse = collapsible && (source.count > 140 || source.contains(where: \.isNewline))
        VStack(alignment: .leading, spacing: style.reader.spacing) {
            if showingSource {
                Text(verbatim: source).font(style.reader.code).textSelection(.enabled)
            } else {
                ReviewProseBlocks(document: document, compact: canCollapse && !expanded)
            }
            if canCollapse || document.transformed || showingSource {
                ProseControls(
                    canCollapse: canCollapse,
                    expanded: $expanded,
                    showingSource: $showingSource,
                )
            }
        }
        .frame(maxWidth: style.reader.width, alignment: .leading)
    }
}

private struct ProseControls: View {
    let canCollapse: Bool
    @Binding var expanded: Bool
    @Binding var showingSource: Bool

    var body: some View {
        HStack {
            if canCollapse, !showingSource {
                Button(expanded ? "Show less" : "Full description") { expanded.toggle() }
                    .diffPill()
            }
            Button(showingSource ? "Show formatted" : "Markdown source") { showingSource.toggle() }
                .font(ReviewFont.caption).buttonStyle(.borderless)
        }
    }
}

struct ReviewExcerpt: View {
    let source: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        var text = ReviewMarkdown(source).excerpt
        // Thread excerpts are inside navigation links. The entire row opens the thread.
        text.link = nil
        return readingText(text, font: style.reader.body)
            .lineSpacing(style.reader.lineSpacing)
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
            """, collapsible: true).padding()
        }.reviewRoot()
    }
#endif
