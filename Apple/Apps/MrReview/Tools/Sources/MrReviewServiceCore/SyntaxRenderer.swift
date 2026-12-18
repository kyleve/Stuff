import Darwin
import Foundation
import MrReviewAPI
import MrReviewRender

/// A burst of file visits must not create a process or retain a source blob
/// for every pending request. The waiting budget includes work ahead of us.
actor SyntaxRenderer {
    private let worker = SyntaxWorker()
    private var pending = 0

    func highlight(_ source: String, language: String) async -> [SyntaxRun]? {
        guard !Task.isCancelled, pending < 8, source.utf8.count <= 256 * 1024,
              SyntaxLanguage.grammar(language) == language else { return nil }
        pending += 1
        defer { pending -= 1 }
        let start = ContinuousClock.now
        do {
            let runs = try await worker.render(
                source,
                language: language,
                until: start + .seconds(3),
            )
            return Task.isCancelled ? nil : runs
        } catch is CancellationError {
            return nil
        } catch {
            // Parser diagnostics can contain private source. Use the existing
            // fixed-name service event, and let the reader keep its plain patch.
            Diagnostics.system.record(.requestFailed, start.duration(to: .now))
            return nil
        }
    }
}

/// Pipe I/O runs on a dedicated serial executor. A request owns the connection
/// until its entire reply has arrived, including on cancellation and timeout.
private actor SyntaxWorker {
    private nonisolated let queue = DispatchSerialQueue(label: "com.stuff.mrreview.syntax")
    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    private var connection: Connection?

    func render(
        _ source: String,
        language: String,
        until deadline: ContinuousClock.Instant,
    ) throws -> [SyntaxRun]? {
        try Task.checkCancellation()
        guard ContinuousClock.now < deadline else { return nil }
        do {
            let session = try connection ?? Connection()
            connection = session
            let request = Request(language: language, source: source)
            return try session.exchange(request, until: deadline)
        } catch {
            // A late reply must never be handed to the next file. Discard
            // both pipes and start a clean worker on the next request.
            connection = nil
            throw error
        }
    }

    private struct Request: Encodable {
        let language: String
        let source: String
    }

    private final class Connection {
        private let process = Process()
        private let input = Pipe()
        private let output = Pipe()
        private let unavailable = HostProblem("Syntax highlighting is unavailable.")

        init() throws {
            let resources = RenderResources.current
            process.currentDirectoryURL = resources.directory
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = [
                "node",
                "--permission",
                "--allow-fs-read=\(resources.modules.path)",
                "--max-old-space-size=192",
                resources.directory.appending(path: "Render/syntax.mjs").path,
            ]
            // In particular, do not honor NODE_OPTIONS, NODE_PATH or credentials.
            process.environment = ProcessInfo.processInfo.environment.filter {
                $0.key == "PATH" || $0.key == "HOME"
            }
            process.standardInput = input
            process.standardOutput = output
            process.standardError = FileHandle.nullDevice
            let writer = input.fileHandleForWriting.fileDescriptor
            guard fcntl(writer, F_SETNOSIGPIPE, 1) == 0,
                  fcntl(writer, F_SETFL, O_NONBLOCK) == 0,
                  fcntl(output.fileHandleForReading.fileDescriptor, F_SETFL, O_NONBLOCK) == 0
            else { throw unavailable }
            try process.run()
        }

        deinit {
            // A grammar may be stuck in a synchronous regular expression. It
            // owns no durable state, so never wait for a cooperative shutdown.
            if process.isRunning {
                kill(process.processIdentifier, SIGKILL)
            }
        }

        func exchange(
            _ request: Request,
            until deadline: ContinuousClock.Instant,
        ) throws -> [SyntaxRun]? {
            var bytes = try JSONEncoder().encode(request)
            bytes.append(10)
            let writer = input.fileHandleForWriting.fileDescriptor
            try bytes.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
                guard let start = buffer.baseAddress else { throw unavailable }
                var offset = 0
                while offset < buffer.count {
                    try ready(writer, Int16(POLLOUT), until: deadline)
                    let count = Darwin.write(
                        writer,
                        start.advanced(by: offset),
                        buffer.count - offset,
                    )
                    if count < 0, errno == EINTR || errno == EAGAIN {
                        continue
                    }
                    guard count > 0 else { throw unavailable }
                    offset += count
                }
            }

            let reader = output.fileHandleForReading.fileDescriptor
            var result = Data()
            var chunk = [UInt8](repeating: 0, count: 16 * 1024)
            while true {
                try ready(reader, Int16(POLLIN), until: deadline)
                let count = Darwin.read(reader, &chunk, chunk.count)
                if count < 0, errno == EINTR || errno == EAGAIN {
                    continue
                }
                guard count > 0, result.count + count <= 1280 * 1024 + 1 else { throw unavailable }
                let part = chunk.prefix(count)
                result.append(contentsOf: part)
                if let newline = part.firstIndex(of: 10) {
                    guard newline == count - 1 else { throw unavailable }
                    return try JSONDecoder().decode([SyntaxRun]?.self, from: result)
                }
            }
        }

        private func ready(
            _ fd: Int32,
            _ event: Int16,
            until deadline: ContinuousClock.Instant,
        ) throws {
            var descriptor = pollfd(fd: fd, events: event, revents: 0)
            while ContinuousClock.now < deadline {
                try Task.checkCancellation()
                let count = poll(&descriptor, 1, 50)
                if count < 0, errno == EINTR {
                    continue
                }
                guard count >= 0 else { throw unavailable }
                if count > 0 {
                    guard descriptor.revents & event != 0 else { throw unavailable }
                    return
                }
            }
            throw unavailable
        }
    }
}
