import MrReviewAPI
import SwiftUI

struct PlacementPreview: View {
    let anchor: DiscussionAnchor
    let source: String
    var code = false
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let excerpt = preview
        let quotedInline = !anchor.spans.isEmpty && excerpt != nil
        VStack(alignment: .leading) {
            if let quote = anchor.quote, !quotedInline {
                Text("Selected words · “\(quote)”").font(ReviewFont.callout)
            }
            Text(anchor.spans.isEmpty ? "Whole passage" : "Exact selection")
                .font(ReviewFont.caption).foregroundStyle(.secondary)
                .accessibilityValue(quotedInline ? anchor.quote
                    .map { "Selected words, " + $0 } ?? "" : "")
            MarginQuote(rule: style.discussion.passageRule) {
                Text(excerpt ?? AttributedString(source))
                    .font(code ? style.reader.code : style.reader.body)
                    .textSelection(.enabled)
            }.padding(.top, style.discussion.quoteInset)
        }
    }

    private var preview: AttributedString? {
        let mapping = ProseMapping(source)
        var value = AttributedString(mapping.text.characters)
        if let quote = anchor.quote, !anchor.spans.isEmpty {
            guard let range = mapping.displayedRange(for: .init(quote: quote, spans: anchor.spans)),
                  let selected = Range(range, in: value) else { return nil }
            value[selected].backgroundColor = style.discussion.selectedFill
            value[selected].inlinePresentationIntent = .stronglyEmphasized
        }
        return value
    }
}
