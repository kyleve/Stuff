import AppKit
import LifecycleKit
import SFSafeSymbols
import SwiftUI

/// Run the same Service Management operations from the release tool without
/// opening a window or giving the installer a second way to manage launchd.
@main
enum EntryPoint {
    @MainActor
    static func main() async {
        guard let flag = CommandLine.arguments.dropFirst().first,
              ["--register", "--unregister", "--status", "--installed", "--restart"].contains(flag)
        else {
            ServerApp.main()
            return
        }
        do {
            let installation = try ServerInstallation.bundled()
            if flag == "--installed" {
                let helper = Process()
                helper.executableURL = installation.executable
                helper.arguments = [installation.checkout.path] + CommandLine.arguments.dropFirst(2)
                var environment = ProcessInfo.processInfo.environment
                environment.removeValue(forKey: "MR_REVIEW_HOME")
                environment.removeValue(forKey: "MR_REVIEW_LEGACY_VOLUME")
                environment.merge(installation.environment) { _, value in value }
                helper.environment = environment
                helper.currentDirectoryURL = installation.executable.deletingLastPathComponent()
                try helper.run()
                helper.waitUntilExit()
                exit(helper.terminationStatus)
            }
            if flag == "--restart" {
                let control = ServerControl(installation: installation)
                let previous: Int32?
                do { previous = try await control.snapshot().status.processID }
                catch ServerError.unavailable { previous = nil }
                try await installation.unregister()
                if let previous {
                    let deadline = ContinuousClock.now.advanced(by: .seconds(35))
                    while kill(previous, 0) == 0, ContinuousClock.now < deadline {
                        try await Task.sleep(for: .milliseconds(100))
                    }
                }
                guard let current = try await control.start(),
                      current.status.processID != previous
                else {
                    throw ServerError.interrupted
                }
            }
            if flag == "--register" {
                try installation.register()
            }
            if flag == "--unregister" {
                try await installation.unregister()
            }
            print(installation.registration)
        } catch {
            FileHandle.standardError
                .write(
                    Data("Could not change server registration. Check Login Items & Extensions.\n"
                        .utf8),
                )
            exit(1)
        }
    }
}

private struct ConnectToServer: LifecycleStep {
    enum ID {
        case connect
    }

    let id = ID.connect
    let model: ServerModel

    func run(_: Void, _: LifecycleStepContext) async throws {
        try await model.connect()
    }
}

private struct ServerApp: App {
    private let model: ServerModel

    init() {
        let model = ServerModel()
        self.model = model
        // The menu remains live after the last window closes.
        Task { await model.observe() }
    }

    var body: some Scene {
        Window("Mr Review Server", id: "server") {
            ServerWindow(model: model)
                .onAppear { model.refresh() }
        }
        .defaultSize(width: 880, height: 620)
        .commands { ServerCommands(model: model) }
        MenuBarExtra {
            ServerMenu(model: model)
        } label: {
            ServerMenuLabel()
        }
    }
}

private struct ServerMenuLabel: View {
    var body: some View {
        Label {
            Text("Mr Review Server")
        } icon: {
            // SwiftUI's named image lookup can miss a PDF outside an asset catalog.
            if let icon = NSImage(named: "ServerMenuTemplate") {
                Image(nsImage: icon).renderingMode(.template)
            } else {
                Image(systemSymbol: .serverRack)
            }
        }
    }
}

extension ServerModel {
    func observe() async {
        let launch = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(ConnectToServer(model: self)),
        )
        await launch.run()
        while !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(12)) }
            catch { return }
            await inspect()
        }
    }
}
