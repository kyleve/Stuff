import SFSafeSymbols
import SwiftUI

struct VehicleChoice: View {
    @Environment(\.gameStyle) private var style
    let vehicle: Vehicle
    let selected: Bool
    let compact: Bool
    let choose: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.panel.radius)
        Button(action: choose) {
            VStack(alignment: .leading, spacing: style.panel.spacing) {
                VehiclePreview(vehicle: vehicle)
                    .frame(maxWidth: .infinity)
                    .frame(height: compact ? style.garage.compactHeight : style.garage
                        .previewHeight)
                    .shadow(color: .black.opacity(0.65), radius: 8, y: 8)
                VehicleTitle(vehicle: vehicle, selected: selected)
                Text(vehicle.detail).font(style.garage.detail).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            .padding(compact ? style.panel.spacing : style.garage.spacing)
            .background(
                RadialGradient(
                    colors: [style.garage.spotlight, style.panel.tile],
                    center: UnitPoint(x: 0.5, y: 0.25),
                    startRadius: 0,
                    endRadius: 200,
                ),
                in: shape,
            )
            .overlay(shape.strokeBorder(selected ? style.orange : style.panel.border, lineWidth: 2))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(vehicle.accessibleName))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct VehiclePreview: View {
    let vehicle: Vehicle

    var body: some View {
        if let image = UIImage(named: vehicle.rawValue + "-preview.webp") {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            Image(systemSymbol: vehicle.symbol)
                .font(.largeTitle)
        }
    }
}

private struct VehicleTitle: View {
    @Environment(\.gameStyle) private var style
    let vehicle: Vehicle
    let selected: Bool

    var body: some View {
        HStack(spacing: style.panel.spacing) {
            Text(vehicle.name).textCase(.uppercase).font(style.garage.model)
            switch vehicle {
                case .opel: EmptyView()
                case .r68: RouteBullet(size: 26)
                case .gvb15g: LineFive(size: 26)
            }
            Spacer(minLength: 4)
            Image(systemSymbol: selected ? .checkmarkCircleFill : .circle)
                .foregroundStyle(selected ? style.orange : style.hud.border)
                .font(.title2)
        }
    }
}

#if DEBUG
    #Preview {
        VehicleChoice(vehicle: .r68, selected: true, compact: false, choose: {}).gameRoot()
    }
#endif
