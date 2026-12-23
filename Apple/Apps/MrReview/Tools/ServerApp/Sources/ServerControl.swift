import Foundation
import MrReviewAPI
import ServiceManagement

/// The signed login item is also the app's installation manifest. Never get paths
/// or command arguments from the checkout or from the network API.
struct ServerInstallation: Sendable {
    let label: String
    let checkout: URL
    let socket: String?
    let executable: URL
    let environment: [String: String]

    private struct Agent: Decodable {
        let Label: String
        let ProgramArguments: [String]
        let EnvironmentVariables: [String: String]
        let BundleProgram: String
    }

    static func bundled() throws -> Self {
        let bundle = Bundle.main
        guard let identifier = bundle.bundleIdentifier else { throw ServerError.installation }
        let label = identifier + ".agent"
        let contents = bundle.bundleURL.appending(path: "Contents")
        let url = contents.appending(path: "Library/LaunchAgents/\(label).plist")
        let job = try PropertyListDecoder().decode(Agent.self, from: Data(contentsOf: url))
        let args = job.ProgramArguments
        let executable = contents.appending(path: "Helpers/mr-review")
        guard job.Label == label, job.BundleProgram == "Contents/Helpers/mr-review",
              args.count >= 3, args[0] == executable.path, args[1].hasPrefix("/"),
              args[2] == "serve",
              FileManager.default.isExecutableFile(atPath: executable.path)
        else { throw ServerError.installation }
        let socket = args.firstIndex(of: "--socket").flatMap { args.dropFirst($0 + 1).first }
        return Self(
            label: label,
            checkout: URL(filePath: args[1]),
            socket: socket,
            executable: executable,
            environment: job.EnvironmentVariables,
        )
    }

    var service: SMAppService {
        .agent(plistName: label + ".plist")
    }

    func register() throws {
        if service.status != .enabled {
            try service.register()
        }
    }

    func unregister() async throws {
        let service = service
        if service.status == .enabled || service
            .status == .requiresApproval
        {
            try await service.unregister()
        }
    }

    var registration: String {
        switch service.status {
            case .enabled: "enabled"
            case .requiresApproval: "requires-approval"
            case .notRegistered: "not-registered"
            case .notFound: "not-found"
            @unknown default: "unknown"
        }
    }
}

enum ServerError: Error {
    case installation
    case unavailable
    case interrupted
    case timeout
}

struct ServerRepository: Decodable, Identifiable {
    let name: String
    let checkedAt: Date?
    let hasIssue: Bool
    var id: String {
        name
    }
}

struct ServerDevice: Decodable, Identifiable {
    let id: String
    let deviceName: String
    let platform: String?
    let pairedAt: Date
    let lastSeen: Date?
    var name: String {
        deviceName
    }
}

struct ServerStatus: Decodable {
    let processID: Int32
    let ready: Bool
    let api: String
    let planCount: Int
    let repositories: [ServerRepository]
    let tailscaleAddress: String?
    let reconciledAt: Date?
}

struct ServerPairing: Identifiable {
    let id = UUID()
    let address: String
    let code: String
    let expires: Date
}

struct ServerSnapshot {
    let status: ServerStatus
    let devices: [ServerDevice]
    let socketReady: Bool
}

/// Subcommands can only reach the authenticated command socket. Even during
/// startup the admin process must never take ownership of the review database.
actor ServerControl {
    let installation: ServerInstallation

    init(installation: ServerInstallation) {
        self.installation = installation
    }

    private nonisolated func invoke(
        _ arguments: [String],
        timeoutSeconds: Int = 12,
    ) throws -> Data {
        let process = Process()
        let output = Pipe()
        process.executableURL = installation.executable
        process.currentDirectoryURL = installation.executable.deletingLastPathComponent()
        process.arguments = [installation.checkout.path, "admin"] + arguments
        process.environment = installation.environment
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.standardOutput = output
        try process.run()
        let timeout = DispatchWorkItem {
            if process.isRunning {
                process.terminate()
            }
        }
        DispatchQueue.global().asyncAfter(
            deadline: .now() + .seconds(timeoutSeconds),
            execute: timeout,
        )
        defer { timeout.cancel() }
        let bytes = try output.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw ServerError.unavailable }
        return bytes
    }

    func snapshot() throws -> ServerSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let status = try decoder.decode(ServerStatus.self, from: invoke(["status"]))
        let devices = try decoder.decode([ServerDevice].self, from: invoke(["devices"]))
        let socketReady = installation.socket.map { path in
            var info = stat()
            return lstat(path, &info) == 0 && info.st_mode & S_IFMT == S_IFSOCK && info
                .st_uid == getuid()
        } ?? false
        return ServerSnapshot(status: status, devices: devices, socketReady: socketReady)
    }

    /// A large checkout can take several minutes to measure. Keep status and
    /// registration checks responsive while the helper scans it.
    @concurrent nonisolated func storage() async throws -> ServerStorageInventory {
        try inventory(["storage"])
    }

    func cleanup(_ preview: ServerStorageInventory.Cleanup) throws -> ServerStorageInventory {
        try inventory(["cleanup", preview.previewID])
    }

    private nonisolated func inventory(_ arguments: [String]) throws -> ServerStorageInventory {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let response = try invoke(arguments, timeoutSeconds: 300)
        return try decoder.decode(ServerStorageInventory.self, from: response)
    }

    func pair() throws -> ServerPairing {
        struct Offer: Decodable {
            let address: String
            let code: String
        }
        let expires = Date.now.addingTimeInterval(300)
        let offer = try JSONDecoder().decode(Offer.self, from: invoke(["pair"]))
        return ServerPairing(address: offer.address, code: offer.code, expires: expires)
    }

    func revoke(_ device: ServerDevice) throws {
        _ = try invoke(["revoke", device.id])
    }

    /// A separate invocation finishes the handoff even if the user quits
    /// the window and menu between unregistering and starting again.
    func restart() throws -> ServerSnapshot {
        let process = Process()
        process.executableURL = Bundle.main.executableURL
        process.arguments = ["--restart"]
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw ServerError.interrupted }
        return try snapshot()
    }

    func start() async throws -> ServerSnapshot? {
        try installation.register()
        guard installation.service.status == .enabled else { return nil }
        let deadline = ContinuousClock.now.advanced(by: .seconds(45))
        while ContinuousClock.now < deadline {
            do { return try snapshot() }
            catch ServerError.unavailable { try await Task.sleep(for: .milliseconds(400)) }
        }
        throw ServerError.timeout
    }
}
