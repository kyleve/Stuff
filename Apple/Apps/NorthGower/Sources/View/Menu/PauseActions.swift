import SFSafeSymbols
import SwiftUI

struct PauseActions: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let compact: Bool

    var body: some View {
        VStack(spacing: style.panel.spacing) {
            PauseHeader(session: session, compact: compact)
            if !compact, !style.panel.stacked {
                DriveButton(title: .mapResume, resume: session.resume)
            }
            ScrollView {
                VStack(spacing: style.panel.spacing) {
                    MenuCommands(session: session)
                    StreetPhotos(session: session)
                    DrivingHelp().padding(.vertical, style.panel.spacing)
                    MenuLine(title: .mapCredits, symbol: .infoCircle, action: session.credits)
                }
                .padding(1)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(compact ? 10 : style.panel.margin)
    }
}

private struct PauseHeader: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let compact: Bool

    var body: some View {
        HStack {
            Text(.mapPaused).textCase(.uppercase).font(style.title)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 6)
            if compact, !style.panel.stacked {
                DriveButton(title: .mapResume, resume: session.resume).frame(maxWidth: 170)
            } else {
                ToolbarAction(title: .mapClose, icon: .xmark, action: session.resume)
                    .buttonStyle(InstrumentStyle())
            }
        }
    }
}

struct MenuLine: View {
    @Environment(\.gameStyle) private var style
    let title: LocalizedStringResource
    let symbol: SFSymbol
    var value: LocalizedStringResource?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: style.panel.spacing) {
                Image(systemSymbol: symbol)
                    .font(.system(size: style.hud.symbolSize)).frame(width: 24)
                let layout = style.panel.stacked
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
                    : AnyLayout(HStackLayout(spacing: 4))
                layout {
                    Text(title)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if !style.panel.stacked {
                        Spacer(minLength: 4)
                    }
                    if let value {
                        Text(value).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 4)
        }
        .buttonStyle(PanelButtonStyle(kind: .tile))
    }
}

#if DEBUG
    #Preview {
        PauseActions(session: PreviewDrive.session(), compact: false).frame(width: 355).gameRoot()
    }
#endif
