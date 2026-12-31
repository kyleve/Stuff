import SFSafeSymbols
import SwiftUI

struct GaragePanel: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let size: CGSize

    var body: some View {
        let compact = size.width < 960 || size.height < 690
        let spacing = compact ? style.panel.spacing : style.garage.spacing
        VStack(spacing: spacing) {
            GarageHeader(close: session.resume)
            let choices = VehicleGrid(
                size: size,
                compact: compact,
                selection: session.instruments.vehicle,
                choose: session.choose,
            )
            ViewThatFits(in: .vertical) {
                choices.fixedSize(horizontal: false, vertical: true)
                ScrollView { choices }
            }
        }
        .padding(compact ? style.panel.spacing : style.panel.margin)
        .frame(maxWidth: style.garage.width)
        .foregroundStyle(.white)
        .background(
            style.panel.background,
            in: RoundedRectangle(cornerRadius: style.panel.radius * 1.5),
        )
        .shadow(color: .black.opacity(0.48), radius: 22)
        .padding(compact ? style.panel.spacing : style.garage.spacing)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(style.panel.shade.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { session.resume() }
    }
}

private struct GarageHeader: View {
    @Environment(\.gameStyle) private var style
    let close: () -> Void

    var body: some View {
        HStack {
            Text(.garageTitle)
                .textCase(.uppercase)
                .font(style.title)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            ToolbarAction(title: .garageClose, icon: .xmark, action: close)
                .buttonStyle(InstrumentStyle())
        }
    }
}

#if DEBUG
    #Preview {
        GaragePanel(session: PreviewDrive.session(), size: CGSize(width: 390, height: 780))
            .gameRoot()
    }
#endif
