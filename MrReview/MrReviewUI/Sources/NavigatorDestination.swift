import SFSafeSymbols
import SwiftUI

struct NavigatorDestination<Detail: View>: View {
    let title: String
    let id: String?
    let selected: Bool
    @ViewBuilder let detail: () -> Detail
    @Environment(\.reviewProgress) private var progress
    @Environment(\.localProgress) private var local

    var body: some View {
        VStack(alignment: .leading) {
            if selected {
                Label(title, systemSymbol: .arrowtriangleRightFill).fontWeight(.semibold)
            } else {
                Text(verbatim: title)
            }
            Group {
                detail()
                if let id, let status = local?.status(id) ?? progress?.status(id) {
                    Text(verbatim: status)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .lineLimit(nil)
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
