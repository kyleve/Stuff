import MrReviewAPI
import SwiftUI

struct CodeBlock: View {
    let text: String
    var language: String?
    @Environment(\.reviewStyle) private var style
    @Environment(\.reviewSyntax) private var syntax
    @State private var highlight: Highlight?

    var body: some View {
        let request = Request(
            source: text,
            language: language,
            generation: syntax?.generation,
            palette: style.syntax,
        )
        let colored = highlight.flatMap { $0.request == request ? $0.text : nil }
        ScrollView(.horizontal) {
            (colored.map(Text.init) ?? Text(verbatim: text))
                .font(style.reader.code)
                .textSelection(.enabled)
                .padding(style.mark.inset)
        }
        .background(style.reader.codeFill, in: RoundedRectangle(cornerRadius: style.reader.radius))
        .task(id: request) { [syntax] in
            guard let request, let syntax, highlight?.request != request, !Task.isCancelled,
                  let tokens = await syntax.snippet(request.source, language: request.language),
                  !tokens.isEmpty, !Task.isCancelled else { return }
            let colored = await request.attributed(tokens)
            guard !Task.isCancelled else { return }
            highlight = Highlight(request: request, text: colored)
        }
    }

    private struct Highlight {
        let request: Request
        let text: AttributedString
    }

    private struct Request: Equatable {
        let source: String
        let language: String
        let generation: UUID

        let palette: MrReviewStylesheet.Syntax

        init?(
            source: String,
            language: String?,
            generation: UUID?,
            palette: MrReviewStylesheet.Syntax,
        ) {
            guard let generation, let language, !language.isEmpty,
                  !source.isEmpty else { return nil }
            self.source = source
            self.language = language
            self.generation = generation
            self.palette = palette
        }

        /// A long fence can have thousands of spans. Build it once, off the UI thread.
        @concurrent func attributed(_ tokens: [SyntaxRun]) async -> AttributedString {
            SyntaxText.attributed(source, runs: tokens, palette: palette)
        }

        /// Token offsets refer to the exact bytes, even for canonically equivalent text.
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.generation == rhs.generation && lhs.language == rhs.language && lhs.palette == rhs
                .palette &&
                lhs.source.utf8.elementsEqual(rhs.source.utf8)
        }
    }
}
