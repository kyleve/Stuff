import MrReviewAPI
import SwiftUI

struct PlacementPreview: View {
    let anchor: DiscussionAnchor
    let source: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.reader.paragraphSpacing) {
            if let quote = anchor.quote {
                Text("Selected words · “\(quote)”").font(.callout)
            }
            Text(anchor.spans.isEmpty ? "Whole passage" : "Exact selection").font(.caption)
            Text(preview).textSelection(.enabled)
        }
    }

    private var preview: AttributedString {
        let mapping = ProseMapping(source)
        var value = AttributedString(mapping.text.characters)
        if let quote = anchor.quote, !anchor.spans.isEmpty {
            if let range = mapping.displayedRange(for: .init(quote: quote, spans: anchor.spans)),
               let selected = Range(range, in: value)
            {
                value[selected].backgroundColor = style.discussion.selectedFill
                value[selected].inlinePresentationIntent = .stronglyEmphasized
            } else {
                return AttributedString(source)
            }
        } else {
            value.backgroundColor = style.discussion.selectedFill
            value.inlinePresentationIntent = .stronglyEmphasized
        }
        return value
    }
}
