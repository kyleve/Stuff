import AppKit
import SFSafeSymbols
import SwiftUI

struct ServerMenu: View {
    @Environment(\.openWindow) private var openWindow
    let model: ServerModel

    var body: some View {
        Text(model.machineName)
        Text(model.statusLabel)
        Divider()
        Button("Open Server Window", systemSymbol: .display) { showWindow() }
        Button("Pair Device…", systemSymbol: .plus) {
            showWindow()
            model.pair()
        }
        .disabled(!model.canPair || model.actionsUnavailable)
        Button("View Activity…", systemSymbol: .waveformPathEcg) {
            model.page = .activity
            showWindow()
        }
        Button(model.startupAction, systemSymbol: model.startupSymbol) {
            showWindow()
            model.requestStartupAction()
        }
        .disabled(model.actionsUnavailable)
        Divider()
        Button("Settings…", systemSymbol: .gearshape) {
            model.page = .settings
            showWindow()
        }
        Button("Quit Mr Review Server") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func showWindow() {
        openWindow(id: "server")
        NSApp.activate()
    }
}

extension ServerModel {
    var actionsUnavailable: Bool {
        !installed || isBusy || isChecking || confirmation != nil || pairing != nil
    }

    var statusLabel: String {
        if isChecking {
            return "Checking server…"
        }
        if needsApproval {
            return "Login item needs approval"
        }
        if isServing {
            return issue == nil ? "Serving reviews" : "Needs attention"
        }
        if isBusy {
            return "Checking server…"
        }
        return isEnabled ? "Server unavailable" : "Server stopped"
    }

    var startupAction: String {
        if needsApproval {
            return "Open System Settings…"
        }
        return isEnabled ? "Restart Server…" : "Start and Enable at Login"
    }

    var startupSymbol: SFSymbol {
        if needsApproval {
            return .gearshape
        }
        return isEnabled ? .arrowClockwise : .play
    }

    func requestStartupAction() {
        if needsApproval {
            openSettings()
        } else if isEnabled {
            confirmation = .restart
        } else {
            enable()
        }
    }
}

struct ServerCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    let model: ServerModel

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") {
                model.page = .settings
                openWindow(id: "server")
                NSApp.activate()
            }
            .keyboardShortcut(",", modifiers: .command)
        }
    }
}
