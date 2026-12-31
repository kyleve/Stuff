import SFSafeSymbols
import SwiftUI

struct OnboardButton: View {
    @Environment(\.gameStyle) private var style
    let action: Instruments.OnboardAction
    let perform: () -> Void

    private var labels: OnboardLabels {
        switch action {
            case .doors: Vehicle.OnboardControl.doors.labels
            case .bell: Vehicle.OnboardControl.bell.labels
        }
    }

    private var title: LocalizedStringResource {
        switch action {
            case .doors(.locked): .controlDoorLocked
            case .doors(.open): .controlDoorOpen
            case .doors(.close): .controlDoorClose
            case .bell: .controlBell
        }
    }

    private var icon: SFSymbol {
        switch action {
            case .doors(.close): .doorSlidingRightHandOpen
            case .doors: .doorSlidingRightHandClosed
            case .bell: .bell
        }
    }

    var body: some View {
        let hint = Text(labels.hint)
        let closing = action == .doors(.close)
        Button(action: perform) {
            HStack(spacing: 8) {
                Image(systemSymbol: icon)
                Text(title).font(style.hud.readout)
                #if targetEnvironment(macCatalyst)
                    Keys(text: labels.key).foregroundStyle(.white)
                #endif
            }
            .padding(.horizontal, 14)
        }
        .buttonStyle(InstrumentStyle(highlighted: closing))
        .foregroundStyle(closing ? style.ink : .white)
        .disabled(action == .doors(.locked))
        .accessibilityLabel(Text(title))
        .accessibilityHint(hint)
        .help(hint)
    }
}

#if DEBUG
    #Preview {
        VStack {
            OnboardButton(action: .doors(.locked)) {}
            OnboardButton(action: .doors(.open)) {}
            OnboardButton(action: .doors(.close)) {}
            OnboardButton(action: .bell) {}
        }.gameRoot()
    }
#endif
