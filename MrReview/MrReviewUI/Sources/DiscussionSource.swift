import SFSafeSymbols
import SwiftUI

struct DiscussionSource: View {
    let title: String
    let status: String?
    let action: () -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation
        Button(action: action) {
            HStack(spacing: tokens.spacing) {
                SourceLabel(title: title, status: status)
                Spacer(minLength: 0)
                Image(systemSymbol: .arrowUpLeft).font(tokens.sourceIcon).accessibilityHidden(true)
            }
            .foregroundStyle(.tint)
            .padding(.horizontal, tokens.surfaceInset)
            .padding(.vertical, tokens.spacing)
            .frame(minHeight: tokens.target)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows this location in the review")
    }
}

private struct SourceLabel: View {
    let title: String
    let status: String?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation
        VStack(alignment: .leading, spacing: tokens.detailSpacing) {
            Text(verbatim: title).font(tokens.sourceTitle)
            if let status {
                Text(verbatim: status).font(tokens.metadata).foregroundStyle(tokens.metadataColor)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

extension View {
    func sourceSurface() -> some View {
        modifier(SourceSurface())
    }
}

private struct SourceSurface: ViewModifier {
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        let tokens = style.conversation
        content.background(tokens.fill, in: RoundedRectangle(cornerRadius: tokens.sourceRadius))
    }
}
