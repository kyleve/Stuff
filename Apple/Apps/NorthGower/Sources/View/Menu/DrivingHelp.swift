import SwiftUI

struct DrivingHelp: View {
    @Environment(\.gameStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.panel.spacing) {
            Eyebrow(label: .controlKeys)
            #if targetEnvironment(macCatalyst)
                KeyReference()
            #else
                Text(.controlTouchHint).font(.footnote)
            #endif
            Text(.mapInstructions).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

private struct KeyReference: View {
    var body: some View {
        KeyRow(label: .controlSteer, keys: "W A S D   ↑ ← ↓ →")
        KeyRow(label: .controlReverse, keys: "S  ↓")
        KeyRow(label: .controlHandbrake, keys: String(localized: .controlSpace))
        KeyRow(label: .garageChange, keys: "G")
        KeyRow(label: .controlCamera, keys: "C")
        KeyRow(label: .controlLookBack, keys: "B")
        KeyRow(label: .controlLights, keys: "H")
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
    #Preview { DrivingHelp().gameRoot() }
#endif
