import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct NavigatorDestination<Detail: View>: View {
    let title: String
    let id: String?
    let selected: Bool
    @ViewBuilder let detail: () -> Detail
    @Environment(\.reviewProgress) private var progress
    @Environment(\.localProgress) private var local

    @Environment(\.reviewStyle) private var style

    private var file: ProgressFile? {
        guard let id else { return nil }
        return local?.file(id) ?? progress?.files.first { $0.id == id }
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
                Text(verbatim: title).fontWeight(selected ? .medium : .regular)
                    .lineLimit(style.sidebar.titleLines).truncationMode(.middle)
                Group {
                    detail()
                    if let id, let status = local?.status(id) ?? file?.statusLabel,
                       status != "Remaining"
                    {
                        Text(verbatim: status)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemSymbol: symbol).font(.subheadline).foregroundStyle(.secondary)
        }
        .font(id == nil ? .subheadline : .body)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct NavigatorProgress: View {
    let select: NavigatorSelection
    @Environment(\.reviewProgress) private var progress
    @Environment(\.localProgress) private var local
    @Environment(\.progressCommands) private var commands

    var body: some View {
        if let commands, let counts = local?.counts ?? progress?.counts {
            Button {
                select { commands.model.visible = true }
            } label: {
                VStack(alignment: .leading) {
                    Text("Review progress")
                    Text(verbatim: counts).font(.caption)
                }
            }
        }
    }
}
