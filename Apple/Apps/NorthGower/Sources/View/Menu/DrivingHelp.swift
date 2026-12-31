import SwiftUI

struct DrivingHelp: View {
    let vehicle: Vehicle
    let onRails: Bool
    @Environment(\.gameStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.panel.spacing) {
            Eyebrow(label: .controlKeys)
            #if targetEnvironment(macCatalyst)
                KeyReference(vehicle: vehicle, onRails: onRails)
            #else
                Text(onRails ? .trackTouchHint : .controlTouchHint).font(.footnote)
                if let control = vehicle.onboardControl {
                    Text(control.labels.hint).font(.footnote)
                }
            #endif
            Text(.mapInstructions).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

private struct KeyReference: View {
    let vehicle: Vehicle
    let onRails: Bool

    var body: some View {
        if onRails {
            KeyRow(label: .controlDrive, keys: "W S   ↑ ↓")
            KeyRow(label: .trackChange, keys: "A D   ← →   X")
        } else {
            KeyRow(label: .controlSteer, keys: "W A S D   ↑ ← ↓ →")
        }
        KeyRow(label: .controlReverse, keys: "S  ↓")
        KeyRow(label: .controlHandbrake, keys: String(localized: .controlSpace))
        KeyRow(label: .garageChange, keys: "G")
        KeyRow(label: .controlCamera, keys: "C")
        KeyRow(label: .controlLookBack, keys: "B")
        KeyRow(label: .controlLights, keys: "H")
        if let control = vehicle.onboardControl {
            KeyRow(label: control.labels.command, keys: control.labels.key)
        }
        KeyRow(label: .conditionsTitle, keys: "T")
        KeyRow(label: .controlHide, keys: "V")
        KeyRow(label: .mapReset, keys: "R")
        KeyRow(label: .controlPause, keys: "M   P   Esc")
        KeyRow(label: .controlOrbit, keys: String(localized: .controlDrag))
    }
}

private struct KeyRow: View {
    let label: LocalizedStringResource
    let keys: String

    var body: some View {
        HStack {
            Text(label).font(.footnote.weight(.semibold))
            Spacer(minLength: 4)
            Keys(text: keys)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
    #Preview { DrivingHelp(vehicle: .gvb15g, onRails: true).gameRoot() }
#endif
