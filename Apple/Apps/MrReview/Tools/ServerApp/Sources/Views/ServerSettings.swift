import SFSafeSymbols
import SwiftUI

struct ServerSettings: View {
    @Bindable var model: ServerModel

    var body: some View {
        ServerGroup(title: "Startup") {
            ServerRow(symbol: .power, title: "Start server at login", detail: startupDetail) {
                Toggle("Start server at login", isOn: $model.launchAtLogin)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .disabled(model.actionsUnavailable)
            }
            ServerRow(symbol: .folder, title: "Private socket", detail: "Used by Tailscale Serve") {
                ConnectionState(model.socketReady ? "Ready" : nil)
            }
            ServerRow(symbol: .gearshape, title: "Login Items & Extensions", detail: nil) {
                Button("Open System Settings…", action: model.openSettings)
            }
        }
        Text(
            "Closing this window or quitting Mr Review Server leaves the server running. Signing out of macOS stops it.",
        )
        .font(.callout)
        .foregroundStyle(.secondary)
        if !model.needsApproval {
            ServerGroup(title: "Service") {
                ServerRow(
                    symbol: .serverRack,
                    title: model.statusLabel,
                    detail: "API \(model.apiVersion)",
                ) {
                    Button(model.startupAction, action: model.requestStartupAction)
                        .disabled(model.actionsUnavailable)
                }
            }
        }
    }

    private var startupDetail: String {
        if model.needsApproval {
            return "Allow background activity in System Settings."
        }
        return "Enabling starts the server now. Turning this off stops it."
    }
}

extension ServerModel {
    fileprivate var launchAtLogin: Bool {
        get { isEnabled || needsApproval }
        set {
            if newValue {
                enable()
            } else {
                confirmation = .disable
            }
        }
    }
}
