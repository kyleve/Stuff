import SFSafeSymbols
import SwiftUI

struct DiscussionByline: View {
    enum Role {
        case reviewer
        case participant
        case agent
    }

    let author: String
    let role: Role
    let timestamp: String
    var link: URL?
    var state: String?
    private static let isoDate = ISO8601DateFormatter()
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation
        HStack(spacing: tokens.spacing) {
            DiscussionAvatar(author: author, role: role)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: tokens.spacing) {
                    name
                    Spacer(minLength: 0)
                    date
                }
                VStack(alignment: .leading, spacing: tokens.detailSpacing) {
                    name
                    date
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(tokens.author)
    }

    @ViewBuilder private var name: some View {
        if let link {
            Link(author, destination: link).tint(.primary).buttonStyle(.borderless)
        } else {
            Text(verbatim: author)
        }
    }

    private var date: some View {
        let time = Self.isoDate.date(from: timestamp).map { Text($0, style: .relative) }
            ?? Text(verbatim: timestamp)
        let label = state.map { Text("\($0) · \(time)") } ?? time
        return label
            .font(style.conversation.metadata).foregroundStyle(style.conversation.metadataColor)
            .help(timestamp)
            .accessibilityLabel([state, timestamp].compactMap(\.self).joined(separator: ", "))
    }
}

private struct DiscussionAvatar: View {
    let author: String
    let role: DiscussionByline.Role
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation.avatar
        let color = role == .reviewer ? tokens.reviewer : tokens.participant
        Group {
            if role == .agent {
                Image(systemSymbol: .terminal)
            } else {
                Text(verbatim: author.prefix(1).uppercased())
            }
        }
        .font(tokens.font)
        .foregroundStyle(color)
        .frame(width: tokens.size, height: tokens.size)
        .background(color.opacity(tokens.fillOpacity), in: Circle())
        .accessibilityHidden(true)
    }
}
