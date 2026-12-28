import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct NavigatorDestination<Detail: View>: View {
    let title: String
    let id: String?
    let selected: Bool
    @ViewBuilder let detail: () -> Detail
    @Environment(\.localProgress) private var local

    @Environment(\.reviewStyle) private var style

    private var file: ProgressFile? {
        guard let id else { return nil }
        return local?.file(id)
    }

    private var symbol: SFSymbol {
        guard let id else { return .number }
        if local?.waiting(id) == true {
            return .clock
        }
        switch file?.state {
            case .reviewed, .acknowledged: return .checkmarkCircle
            case .skipped: return .forward
            default: return .docText
        }
    }

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: style.sidebar.spacing) {
                Text(verbatim: title).fontWeight(selected ? .bold : .medium)
                    .lineLimit(style.sidebar.titleLines).truncationMode(.middle)
                Group {
                    detail()
                    if let id, let status = local?.status(id),
                       status != "Remaining"
                    {
                        Text(verbatim: status)
                    }
                }
                .font(ReviewFont.caption)
                .foregroundStyle(style.sidebar.metadata)
            }
        } icon: {
            Image(systemSymbol: symbol)
                .font(ReviewFont.subheadline)
                .foregroundStyle(selected ? style.sidebar.link : style.sidebar.metadata)
        }
        .labelStyle(DestinationLabelStyle())
        .font(id == nil ? ReviewFont.subheadline : ReviewFont.body)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct DestinationLabelStyle: LabelStyle {
    @Environment(\.reviewStyle) private var style

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: style.sidebar.searchInset) {
            configuration.icon.frame(minWidth: style.sidebar.rowHorizontal)
            configuration.title
        }
    }
}

struct NavigatorProgress: View {
    let select: NavigatorSelection
    @Environment(\.localProgress) private var local
    @Environment(\.progressCommands) private var commands

    var body: some View {
        if let commands, let counts = local?.counts {
            Button {
                select { commands.model.visible = true }
            } label: {
                VStack(alignment: .leading) {
                    Text("Review progress")
                    Text(verbatim: counts).font(ReviewFont.caption)
                }
            }
        }
    }
}
