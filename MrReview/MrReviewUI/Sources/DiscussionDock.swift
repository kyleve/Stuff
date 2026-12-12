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
                        .padding(style.discussion.inset)
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) {
                            composerHeight = $0
                        }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(composerHeight ?? space.size.height, space.size.height * 0.55))
            }
        }
        .background(style.discussion.background)
    }
}

struct ReplyPrompt: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemSymbol: .arrowshapeTurnUpLeft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .discussionEditor()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
        let tokens = style.discussion
        let shape = RoundedRectangle(cornerRadius: tokens.editorRadius)
        content
            .padding(tokens.inset)
            .background(.background, in: shape)
            .overlay {
                shape.inset(by: -tokens.outlineWidth)
                    .strokeBorder(tokens.outline, lineWidth: tokens.outlineWidth)
                    .allowsHitTesting(false)
            }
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
