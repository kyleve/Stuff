import SFSafeSymbols
import SwiftUI

/// Both panels live inside the deck, whose close button already acts on the last card.
struct DiscussionHeader<Actions: View>: View {
    let title: String
    let back: (() -> Void)?
    @ViewBuilder let actions: () -> Actions
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation
        HStack(spacing: 0) {
            if let back {
                Button("Back", systemSymbol: .chevronBackward, action: back)
                    .help("Back")
            }
            Text(verbatim: title)
                .font(tokens.title)
                .padding(.leading, back == nil ? tokens.inset : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            actions()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(HeaderActionStyle())
        .padding(.trailing, tokens.spacing)
        .padding(.vertical, tokens.detailSpacing)
        .frame(minHeight: tokens.headingHeight)
        .background(style.deck.surface)
    }
}

private struct HeaderActionStyle: ButtonStyle {
    @Environment(\.reviewStyle) private var style
    func makeBody(configuration: Configuration) -> some View {
        let tokens = style.conversation
        configuration.label
            .font(ReviewFont.body.weight(.semibold))
            .foregroundStyle(.primary)
            .opacity(configuration.isPressed ? tokens.pressedOpacity : 1)
            .frame(minWidth: tokens.target, minHeight: tokens.target)
            .contentShape(.rect)
    }
}

struct ConversationSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Text(verbatim: title)
            .font(style.conversation.sectionTitle)
            .foregroundStyle(style.deck.ink)
            .accessibilityAddTraits(.isHeader)
        content()
    }
}

extension View {
    func conversationList() -> some View {
        modifier(ConversationListStyle())
    }
}

private struct ConversationListStyle: ViewModifier {
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        content
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .listSectionSpacing(0)
            .background(style.deck.surface)
    }
}
