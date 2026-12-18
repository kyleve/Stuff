import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct SourceDetails<Content: View>: View {
    let reader: PullReader
    let anchor: CodeAnchor
    let status: String?
    @ViewBuilder let content: () -> Content
    @State private var expanded = false
    @Environment(\.reviewStyle) private var style
    @Environment(\.revealReview) private var revealReview

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.spacing) {
            HStack(spacing: 0) {
                DiscussionSource(title: anchor.label, status: status) {
                    revealReview?()
                    reader.go(anchor.destination)
                }
                OriginalSourceButton(expanded: $expanded)
            }
            .sourceSurface()
            if expanded {
                content()
            }
        }
    }
}

private struct OriginalSourceButton: View {
    @Binding var expanded: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation
        Button { expanded.toggle() } label: {
            Label("Original source", systemSymbol: expanded ? .infoCircleFill : .infoCircle)
                .labelStyle(.iconOnly)
                .font(tokens.sourceIcon)
                .frame(minWidth: tokens.target, minHeight: tokens.target)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(expanded ? Color.accentColor : tokens.metadataColor)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .help(expanded ? "Hide original source" : "Show original source")
    }
}
