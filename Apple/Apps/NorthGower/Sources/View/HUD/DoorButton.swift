import SFSafeSymbols
import SwiftUI

struct DoorButton: View {
    @Environment(\.gameStyle) private var style
    let action: PassengerDoors.Action
    let toggle: () -> Void

    private var title: LocalizedStringResource {
        switch action {
            case .locked: .controlDoorLocked
            case .open: .controlDoorOpen
            case .close: .controlDoorClose
        }
    }

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 8) {
                Image(systemSymbol: action == .close ? .doorSlidingRightHandOpen :
                    .doorSlidingRightHandClosed)
                Text(title).font(style.hud.readout)
                #if targetEnvironment(macCatalyst)
                    Keys(text: "O").foregroundStyle(.white)
                #endif
            }
            .padding(.horizontal, 14)
        }
        .buttonStyle(InstrumentStyle(highlighted: action == .close))
        .foregroundStyle(action == .close ? style.ink : .white)
        .disabled(action == .locked)
        .accessibilityLabel(Text(title))
        .accessibilityHint(Text(.controlDoorHint))
        .help(Text(.controlDoorHint))
    }
}

#if DEBUG
    #Preview {
        VStack {
            DoorButton(action: .locked) {}
            DoorButton(action: .open) {}
            DoorButton(action: .close) {}
        }.gameRoot()
    }
#endif
