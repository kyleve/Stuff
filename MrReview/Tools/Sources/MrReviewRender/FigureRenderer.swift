import Darwin
import Foundation

/// Keep document markup out of the app and the privileged service process.
/// Each conversion gets a fresh offline browser and a private, short-lived directory.
public enum FigureRenderer {
    public enum Failure: Error {
        case unsupported
        case unavailable
        case timedOut
    }

    private static let capacity = Capacity()

    public static func png(_ data: Data, mediaType: String) async throws -> Data {
        guard data.count <= 2_000_000,
              ["image/svg+xml", "text/vnd.mermaid"].contains(mediaType)
        else {
            throw Failure.unsupported
        }
        try await capacity.acquire()
        do {
            let result = try await render(data, mediaType: mediaType)
            await capacity.release()
            return result
        } catch {
            await capacity.release()
            throw error
        }
    }

    private static func render(_ data: Data, mediaType: String) async throws -> Data {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try manager.createDirectory(
            at: directory,
            withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700],
        )
        defer { try? manager.removeItem(at: directory) }
        try data.write(to: directory.appendingPathComponent("input"))
        let script = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Render/render.mjs")
        let task = Process()
        task.currentDirectoryURL = directory
        task.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        task.arguments = ["node", "--max-old-space-size=192", script.path, mediaType]
        let allowed = ["PATH", "HOME", "TMPDIR", "PLAYWRIGHT_BROWSERS_PATH"]
        task.environment = ProcessInfo.processInfo.environment.filter { allowed.contains($0.key) }
        task.standardInput = FileHandle.nullDevice
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try task.run()
        let deadline = ContinuousClock.now + .seconds(16)
        do {
            while task.isRunning {
                guard ContinuousClock.now < deadline else { throw Failure.timedOut }
                try await Task.sleep(for: .milliseconds(50))
            }
        } catch {
            // Keep the capacity slot and scratch directory until the helper exits.
            // Cancellation of the caller must not cancel this cleanup wait.
            await Task.detached {
                if task.isRunning {
                    task.terminate()
                }
                let grace = ContinuousClock.now + .seconds(2)
                while task.isRunning, ContinuousClock.now < grace {
                    try? await Task.sleep(for: .milliseconds(30))
                }
                if task.isRunning {
                    kill(task.processIdentifier, SIGKILL)
                }
                task.waitUntilExit()
            }.value
            throw error
        }
        guard task.terminationStatus == 0 else { throw Failure.unavailable }
        let result = try Data(contentsOf: directory.appendingPathComponent("preview.png"))
        guard result.count <= 8_000_000,
              result.starts(with: [137, 80, 78, 71, 13, 10, 26, 10])
        else {
            throw Failure.unsupported
        }
        return result
    }

    private actor Capacity {
        private var active = 0

        func acquire() async throws {
            let deadline = ContinuousClock.now + .seconds(30)
            while active >= 2 {
                guard ContinuousClock.now < deadline else { throw Failure.timedOut }
                try await Task.sleep(for: .milliseconds(80))
            }
            try Task.checkCancellation()
            active += 1
        }

        func release() {
            active -= 1
        }
    }
}
