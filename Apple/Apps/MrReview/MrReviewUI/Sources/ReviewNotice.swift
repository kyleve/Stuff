import SFSafeSymbols
import SwiftUI

struct ReviewNotice: View {
    let message: String
    var compact: String?
    var details: (() -> Void)?
    var action: ReviewToasts.Action?
    var busy = false
    @Environment(\.reviewStyle) private var style

    private var tint: Color {
        details == nil ? style.deck.ink : style.notice.ink
    }

    var body: some View {
        let layout = style.notice.stacksActions ?
            AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) :
            AnyLayout(HStackLayout(spacing: style.floatingCapsule.gap))
        layout {
            if let details {
                Button(action: details) { label }
                    .accessibilityLabel(Text(verbatim: message))
                    .accessibilityHint("Show connection details")
            } else {
                label
            }
            if let action {
                Button(action: action.perform) {
                    Text(verbatim: action.title)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, style.notice.buttonInset)
                        .padding(.vertical, style.floatingCapsule.rim)
                        .background(tint.opacity(style.notice.highlight), in: Capsule())
                        .frame(minHeight: style.floatingCapsule.target)
                        .contentShape(.capsule)
                }
                .disabled(busy)
            }
        }
        .buttonStyle(.plain)
        .font(ReviewFont.headline)
        .foregroundStyle(tint)
        .padding(.leading, style.notice.inset)
        .padding(.trailing, style.floatingCapsule.gap)
        .padding(.vertical, style.notice.vertical)
        .frame(maxWidth: style.decisionBar.maximumWidth)
        .background { NoticeSurface(warning: details != nil) }
        .padding(.horizontal, style.floatingCapsule.margin)
        .padding(.top, style.floatingCapsule.clearance)
        .accessibilityElement(children: .contain)
    }

    private var label: some View {
        HStack(spacing: style.floatingCapsule.gap) {
            Image(systemSymbol: details == nil ? .checkmarkCircle : .icloudSlash)
                .font(.body)
                .accessibilityHidden(true)
            ViewThatFits(in: .horizontal) {
                Text(verbatim: message).fixedSize()
                Text(verbatim: compact ?? message).fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: style.floatingCapsule.target)
        .contentShape(.rect)
    }
}

private struct NoticeSurface: View {
    let warning: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.notice.radius)
        let fill = warning ? style.notice.fill : style.deck.surface
        shape.fill(.regularMaterial)
            .overlay(shape.fill(fill.opacity(style.notice.opacity)))
            .overlay(shape.strokeBorder(style.deck.edgeInk, lineWidth: style.deck.keyline))
            .shadow(color: style.deck.edgeInk, radius: style.floatingCapsule.gap)
            .allowsHitTesting(false)
    }
}

#if DEBUG
    #Preview("Review decision") {
        ReviewNotice(message: "File marked reviewed", action: .init(title: "Undo", perform: {}))
            .reviewRoot()
    }
#endif
