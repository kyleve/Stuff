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
                VehicleTitle(labels: vehicle.labels, selected: selected, compact: compact)
                Text(vehicle.labels.detail).font(style.garage.detail).foregroundStyle(.secondary)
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
        .accessibilityLabel(Text(vehicle.labels.accessibleName))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct VehiclePreview: View {
    let vehicle: Vehicle

    var body: some View {
        if let image = UIImage(named: vehicle.rawValue + "-preview.webp") {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            Image(systemSymbol: vehicle.labels.symbol)
                .font(.largeTitle)
        }
    }
}

private struct VehicleTitle: View {
    @Environment(\.gameStyle) private var style
    let labels: VehicleLabels
    let selected: Bool
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 4 : style.panel.spacing) {
            Text(labels.name).textCase(.uppercase)
                .font(compact ? style.garage.compactModel : style.garage.model)
            if let route = labels.route {
                RouteBullet(route: route, size: compact ? 20 : 26)
            }
            Spacer(minLength: 0)
            Image(systemSymbol: selected ? .checkmarkCircleFill : .circle)
                .foregroundStyle(selected ? style.orange : style.hud.border)
                .font(compact ? .body : .title2)
        }
    }
}

#if DEBUG
    #Preview {
        VehicleChoice(vehicle: .r68, selected: true, compact: false, choose: {}).gameRoot()
    }
#endif
