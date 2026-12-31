import SFSafeSymbols
import SwiftUI

struct GaragePanel: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let size: CGSize

    var body: some View {
        let short = size.height < 510
        let stacked = size.width < 540 || style.panel.stacked
        let spacing = short ? style.panel.spacing : style.garage.spacing
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))
        VStack(spacing: spacing) {
            HStack {
                Text(.garageTitle)
                    .textCase(.uppercase)
                    .font(style.title)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                ToolbarAction(title: .garageClose, icon: .xmark, action: session.resume)
                    .buttonStyle(InstrumentStyle())
            }
            let choices = layout {
                ForEach(Vehicle.allCases, id: \.self) { vehicle in
                    VehicleChoice(
                        vehicle: vehicle,
                        selected: session.instruments.vehicle == vehicle,
                        compact: short || (stacked && size.height < 930) || size.width < 820,
                    ) {
                        session.choose(vehicle)
                    }
                }
            }
            ViewThatFits(in: .vertical) {
                choices.fixedSize(horizontal: false, vertical: true)
                ScrollView { choices }
            }
        }
        .padding(short ? style.panel.spacing : style.panel.margin)
        .frame(maxWidth: style.garage.width)
        .foregroundStyle(.white)
        .background(
            style.panel.background,
            in: RoundedRectangle(cornerRadius: style.panel.radius * 1.5),
        )
        .shadow(color: .black.opacity(0.48), radius: 22)
        .padding(short ? style.panel.spacing : style.garage.spacing)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(style.panel.shade.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { session.resume() }
    }
}

#if DEBUG
    #Preview {
        GaragePanel(session: PreviewDrive.session(), size: CGSize(width: 390, height: 780))
            .gameRoot()
    }
#endif
