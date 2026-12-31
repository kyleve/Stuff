import SwiftUI

struct VehicleGrid: View {
    @Environment(\.gameStyle) private var style
    let size: CGSize
    let compact: Bool
    let selection: Vehicle
    let choose: (Vehicle) -> Void

    var body: some View {
        let cars = Vehicle.allCases
        let columns = style.panel.stacked ? 1 : (size.width < 660 ? 2 : 4)
        let rows = (cars.count + columns - 1) / columns
        let rowHeight = (size.height - 80) / CGFloat(rows)
        let preview = compact ? min(style.garage.compactHeight, max(42, rowHeight - 88))
            : style.garage.previewHeight
        let spacing = compact ? style.panel.spacing : style.garage.spacing
        VStack(spacing: spacing) {
            ForEach(0 ..< rows, id: \.self) { row in
                let vehicles = cars.dropFirst(row * columns).prefix(columns)
                HStack(spacing: spacing) {
                    ForEach(vehicles, id: \.self) { vehicle in
                        VehicleChoice(
                            vehicle: vehicle,
                            selected: selection == vehicle,
                            compact: compact,
                            horizontal: columns > 1 && vehicles.count == 1,
                            previewHeight: preview,
                        ) {
                            choose(vehicle)
                        }
                    }
                }
            }
        }
    }
}

#if DEBUG
    #Preview {
        VehicleGrid(
            size: CGSize(width: 390, height: 760),
            compact: true,
            selection: .powell,
            choose: { _ in },
        ).gameRoot()
    }
#endif
