import MrReviewAPI
import SwiftUI

/// A note's destination can be in another file. Recover its formatting and
/// link base from the page where the author wrote the question. Parse a list
/// once even when several of its questions appear beside the same passage.
struct PlanFocusIndex {
    struct Entry {
        let page: ReviewDocument
        let text: AttributedString
    }

    private var entries: [String: Entry] = [:]

    init(_ content: ReviewContent) {
        let byPage = Dictionary(grouping: content.focus, by: \.sourcePageID)
        for page in content.pages {
            guard let notes = byPage[page.id] else { continue }
            let byLine = Dictionary(grouping: notes, by: \.sourceLine)
            var lines = notes.compactMap(\.sourceLine).sorted()[...]
            for block in page.blocks where block.kind == .paragraph || block.kind == .list {
                lines = lines.drop(while: { $0 < block.line })
                guard let first = lines.first, first <= block.endLine,
                      let parsed = try? AttributedString(
                          markdown: block.source,
                          options: .init(appliesSourcePositionAttributes: true),
                      ) else { continue }
                for (intent, range) in parsed.runs[\.presentationIntent] {
                    let paragraph = parsed[range]
                    guard intent?.components.first?.kind == .paragraph,
                          let line = paragraph.runs.first?.markdownSourcePosition?.startLine,
                          let questions = byLine[block.line + line - 1] else { continue }
                    var text = AttributedString(paragraph)
                    text.presentationIntent = nil
                    // Never give a saved plain-text question a nearby item's links.
                    let saved = Self.savedReason(text)
                    for question in questions
                        where saved == question.reason || text.characters
                        .elementsEqual(question.reason)
                    {
                        entries[question.id] = Entry(
                            page: page,
                            text: text.resolvingReviewLinks(.plan),
                        )
                    }
                }
            }
        }
    }

    /// Swift Markdown keeps backticks and single tildes in a question's
    /// plainText. Foundation represents those delimiters as inline styles.
    private static func savedReason(_ text: AttributedString) -> String {
        var result = ""
        var struck = false
        for (intent, range) in text.runs[\.inlinePresentationIntent] {
            let next = intent?.contains(.strikethrough) == true
            if next != struck {
                result += "~"
                struck = next
            }
            let part = String(text[range].characters)
            result += intent?.contains(.code) == true ? "`\(part)`" : part
        }
        if struck {
            result += "~"
        }
        return result
    }

    subscript(_ note: ReviewFocus) -> Entry? {
        entries[note.id]
    }
}

struct PlanFocusText: View {
    let note: ReviewFocus
    let index: PlanFocusIndex
    var follow: ((URL, ReviewDocument) -> OpenURLAction.Result)?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let entry = index[note]
        readingText(text(entry), font: style.reader.body)
            .lineSpacing(style.reader.lineSpacing)
            .frame(maxWidth: style.reader.width, alignment: .leading)
            .environment(\.openURL, OpenURLAction { url in
                guard let entry, let follow else { return .discarded }
                return follow(url, entry.page)
            })
    }

    private func text(_ entry: PlanFocusIndex.Entry?) -> AttributedString {
        guard var text = entry?.text else { return AttributedString(note.reason) }
        // Inside the focus picker the whole row jumps to the verified passage.
        if follow == nil {
            text.link = nil
        }
        return text
    }
}

#if DEBUG
    #Preview("Focus areas") { ReaderSnapshots.snapshotPreviews }
#endif
