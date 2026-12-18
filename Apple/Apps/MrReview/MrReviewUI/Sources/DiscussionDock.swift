import SFSafeSymbols
import SwiftUI

/// Keep one editor mounted while the keyboard, window or text size changes.
/// In a short window the controls scroll independently so the conversation
/// and even a long save failure remain reachable.
struct DiscussionDock<Content: View, Composer: View>: View {
    @ViewBuilder let content: Content
    @ViewBuilder let composer: Composer
    @Environment(\.reviewStyle) private var style
    @State private var composerHeight: CGFloat?

    var body: some View {
        GeometryReader { space in
            VStack(spacing: 0) {
                content.frame(maxHeight: .infinity)
                ScrollView {
                    VStack(alignment: .leading) { composer }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(style.conversation.inset)
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) {
                            composerHeight = $0
                        }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(composerHeight ?? space.size.height, space.size.height * 0.55))
            }
        }
        .background(style.deck.surface)
    }
}

struct ReplyPrompt: View {
    let title: String
    var destination: String?
    let action: () -> Void

    @Environment(\.reviewStyle) private var style

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: style.conversation.spacing) {
                DraftHeading(replying: true, destination: destination)
                Text(verbatim: title)
                    .font(style.conversation.message)
                    .foregroundStyle(style.conversation.metadataColor)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .discussionEditor()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct DraftHeading: View {
    let replying: Bool
    var destination: String?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                heading
                if let destination {
                    Spacer(minLength: 0)
                    Text(verbatim: destination).font(style.conversation.metadata)
                }
            }
            VStack(alignment: .leading, spacing: style.conversation.detailSpacing) {
                heading
                if let destination {
                    Text(verbatim: destination).font(style.conversation.metadata)
                }
            }
        }
        .foregroundStyle(style.conversation.metadataColor)
    }

    private var heading: some View {
        Label(replying ? "Draft reply" : "Draft comment", systemSymbol: .pencil)
            .font(style.conversation.label)
            .accessibilityAddTraits(.isHeader)
    }
}

struct DraftField: View {
    let prompt: String
    @Binding var text: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        TextField(prompt, text: $text, axis: .vertical)
            .textFieldStyle(.plain)
            .font(style.conversation.message)
            .lineSpacing(style.conversation.lineSpacing)
            .lineLimit(2 ... 7)
    }
}

extension View {
    func discussionEditor() -> some View {
        modifier(DiscussionEditorSurface())
    }
}

private struct DiscussionEditorSurface: ViewModifier {
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        let tokens = style.conversation
        content
            .padding(tokens.surfaceInset)
            .background(tokens.fill, in: RoundedRectangle(cornerRadius: tokens.radius))
    }
}

struct MarginQuote<Content: View>: View {
    let rule: Color
    @ViewBuilder let content: Content
    @Environment(\.reviewStyle) private var style

    var body: some View {
        content
            .lineSpacing(style.discussion.lineSpacing)
            .padding(.leading, style.discussion.quoteInset)
            .overlay(alignment: .leading) {
                Capsule().fill(rule).frame(width: style.discussion.ruleWidth)
            }
    }
}
