import SFSafeSymbols
import SwiftUI

struct DestinationPicker: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession

    var body: some View {
        Menu {
            DestinationRows(session: session)
        } label: {
            HStack(spacing: style.panel.spacing) {
                Image(systemSymbol: .mappinAndEllipse).foregroundStyle(style.orange)
                    .font(.system(size: style.hud.symbolSize))
                Text(style.panel.stacked ? .mapVisits : .mapChoose)
                    .font(style.panel.label)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: style.panel.spacing)
                Image(systemSymbol: .chevronDown).font(.system(size: style.hud.symbolSize * 0.8))
            }
            .padding(.horizontal, style.panel.margin)
            .frame(maxWidth: style.panel.stacked ? .infinity : 335, minHeight: style.minimumTap)
            .background(style.ink, in: RoundedRectangle(cornerRadius: style.panel.radius))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .accessibilityLabel(Text(.mapChoose))
        .accessibilityHint(Text(.mapInteraction))
        .help(Text(.mapInteraction))
    }
}

private struct DestinationRows: View {
    let session: DriveSession

    var body: some View {
        Section {
            ForEach(session.survey.starts, id: \.self) { start in
                Button { session.start(at: start.pose) } label: {
                    Text(verbatim: start.name)
                }
            }
        }
    }
}

#if DEBUG
    #Preview { DestinationPicker(session: PreviewDrive.session()).gameRoot() }
#endif
