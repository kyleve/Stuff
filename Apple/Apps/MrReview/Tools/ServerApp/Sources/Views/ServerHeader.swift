import SFSafeSymbols
import SwiftUI

struct ServerHeader: View {
    let model: ServerModel

    var body: some View {
        HStack(spacing: 12) {
            if let icon = NSImage(named: NSImage.computerName) {
                Image(nsImage: icon).resizable().scaledToFit()
                    .frame(width: 118, height: 118)
                    .frame(height: 82)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(model.machineName).font(.largeTitle.bold())
                Label(model.statusLabel, systemSymbol: .circleFill)
                    .imageScale(.small)
                    .foregroundStyle(statusColor)
                    .fontWeight(.medium)
            }
            Spacer(minLength: 0)
            Button(
                actionTitle,
                systemSymbol: model.startupSymbol,
                action: model.requestStartupAction,
            )
            .help(model.startupAction)
            .disabled(model.actionsUnavailable)
            .fixedSize()
        }
    }

    private var actionTitle: String {
        if model.needsApproval {
            return "Settings…"
        }
        return model.isEnabled ? "Restart…" : "Enable"
    }

    private var statusColor: Color {
        if model.needsApproval || model.issue != nil {
            return .serverWarning
        }
        return model.isServing ? .serverReady : .secondary
    }
}
