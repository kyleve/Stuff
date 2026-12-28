import SwiftUI

extension MrReviewStylesheet {
    struct Conversation: Equatable {
        var inset: CGFloat = 14
        var gap: CGFloat = 18
        var selectionOpacity = 0.1
        var spacing: CGFloat = 7
        var detailSpacing: CGFloat = 4
        var surfaceInset: CGFloat = 12
        var target: CGFloat = 44
        var fill: Color
        var message: Font
        var lineSpacing: CGFloat
        var blockSpacing: CGFloat
        var headingHeight: CGFloat = 58
        var title = ReviewFont.cardTitle
        var sectionTitle = ReviewFont.sectionTitle
        var threadTitle = ReviewFont.subject
        var excerpt = ReviewFont.body
        var sourceTitle = ReviewFont.body.weight(.semibold)
        var radius: CGFloat = 15
        var sourceRadius: CGFloat = 12
        var sourceIcon = ReviewFont.body.weight(.medium)
        var metadata = ReviewFont.caption
        var metadataColor: Color
        var label = ReviewFont.subheadline.weight(.semibold)
        var author = ReviewFont.body.weight(.semibold)
        var action = ReviewFont.callout.weight(.semibold)
        var pressedOpacity: Double = 0.55

        struct Avatar: Equatable {
            var size: CGFloat = 24
            var font = Font.system(size: 11, weight: .semibold)
            var reviewer = Color.blue
            var participant = Color.indigo
            var fillOpacity: Double = 0.14
        }

        var avatar = Avatar()
    }

    var conversation: Conversation {
        let size = reader.type.pointSize * 0.9
        return Conversation(
            fill: deck.soft,
            message: .system(size: size),
            lineSpacing: size * 0.22,
            blockSpacing: size * 0.7,
            metadataColor: sidebar.metadata,
        )
    }
}

struct DiscussionActionStyle: ButtonStyle {
    @Environment(\.reviewStyle) private var style
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let tokens = style.conversation
        configuration.label
            .font(tokens.action)
            .foregroundStyle(enabled ? Color.accentColor : Color.secondary)
            .opacity(configuration.isPressed ? tokens.pressedOpacity : 1)
            .frame(minWidth: tokens.target, minHeight: tokens.target)
            .contentShape(.rect)
    }
}
