import SFSafeSymbols
import SwiftUI

struct ServerDevices: View {
    let model: ServerModel

    var body: some View {
        ServerGroup(title: heading) {
            if let devices = model.devices {
                if devices.isEmpty {
                    Text("No paired devices.")
                }
                ForEach(devices) { device in
                    ServerRow(symbol: device.symbol, title: device.name, detail: device.subtitle) {
                        Button("Revoke…", role: .destructive) {
                            model.confirmation = .revoke(device)
                        }
                        .buttonStyle(.link)
                        .foregroundStyle(.red)
                        .accessibilityLabel("Revoke access for \(device.name)")
                        .disabled(model.actionsUnavailable)
                    }
                }
            } else {
                Text("A connection to the server is needed to check devices.")
            }
        }
        Text(
            "Paired devices have full access to this review library. A revoked device must pair again before it can reconnect.",
        )
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    private var heading: String {
        guard let devices = model.devices else { return "Paired devices" }
        return "Paired devices · \(devices.count.formatted())"
    }
}

extension ServerDevice {
    fileprivate var symbol: SFSymbol {
        switch platform {
            case "mac": .laptopcomputer
            case "ios": .iphone
            default: .display
        }
    }

    var subtitle: String {
        let date = lastSeen ?? pairedAt
        let prefix = lastSeen == nil ? "Paired" : "Last seen"
        return "\(prefix) \(date.formatted(date: .abbreviated, time: .shortened)) · \(id.prefix(8))"
    }
}
