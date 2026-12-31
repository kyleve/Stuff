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
                    DrivingHelp(
                        vehicle: session.instruments.vehicle,
                        onRails: session.instruments.track != nil,
                    ).padding(
                        .vertical,
                        style.panel.spacing,
                    )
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

#if DEBUG
    #Preview {
        PauseActions(session: PreviewDrive.session(), compact: false).frame(width: 355).gameRoot()
    }
#endif
