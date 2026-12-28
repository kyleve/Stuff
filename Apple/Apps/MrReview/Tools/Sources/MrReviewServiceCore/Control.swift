import Darwin
import Foundation
import MrReviewAPI

/// Only the local operator can issue pairing codes. Keep this protocol entirely off
/// the paired listener, even for requests from loopback.
enum LocalCommand: Codable, Sendable {
    case maintenance(MaintenanceCommand, worktree: UUID? = nil)
    case worktree(WorktreeCommand)
    case catalog(PullCatalogCommand)
    case status
    case adminStatus
    case storage
    case cleanup(previewID: String)
    case list
    case read(String, worktree: UUID? = nil)
    case pair(local: Bool)
    case devices
    case revoke(String)
    case link(
        String,
        section: String?,
        revision: String?,
        from: String?,
        thread: String?,
        note: String?,
        worktree: UUID? = nil,
    )
}

private struct ProtocolVersion: Decodable {
    let build: String
}

private struct Envelope: Codable {
    let build: String
    let command: LocalCommand
}

private enum Reply: Codable {
    case success(Data)
    case failure(String)
}

func explanation(_ error: any Error) -> String {
    if let problem = error as? HostProblem {
        return problem.message
    }
    if let access = error as? Access {
        switch access {
            case .invalid: return "Invalid request."
            case .missing: return "The requested plan, page, asset or device is unavailable."
            case .unauthorized: return "This registration did not recognize those credentials."
            case .revoked: return "The owner revoked this device. Pair again."
            case .denied: return "Access denied."
            case .unavailable: return "Service unavailable."
            case .stale: return "This draft changed. Refresh before continuing."
            case .unsupported: return "This figure has no supported preview."
        }
    }
    return "The operation failed. Check the checkout, registration and local service."
}

/// The command socket lives in a verified mode-0700 directory. Authenticate
/// both peers using the kernel before accepting any bytes, including replies.
final class Control: Sendable {
    private let descriptor: Int32
    private let path: URL
    private static let unavailable =
        HostProblem("Private owner busy, starting or inaccessible. Retry shortly.")

    init(path: URL) throws {
        try Installation.secureDirectory(path.deletingLastPathComponent())
        descriptor = try Self.makeSocket()
        self.path = path
        let fd = descriptor
        // Only the exclusive owner creates this listener. A previous process
        // may have been killed without unlinking the socket.
        unlink(path.path)
        let result = Self.withAddress(path) { bind(fd, $0, $1) }
        guard result == 0, listen(fd, 8) == 0 else {
            close(fd)
            throw Self.unavailable
        }
    }

    deinit {
        close(descriptor)
        unlink(path.path)
    }

    private static func makeSocket() throws -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw unavailable }
        guard fcntl(fd, F_SETFD, FD_CLOEXEC) == 0 else {
            close(fd)
            throw unavailable
        }
        return fd
    }

    private static func withAddress(
        _ path: URL,
        operation: (UnsafePointer<sockaddr>, socklen_t) -> Int32,
    ) -> Int32 {
        var address = sockaddr_un()
        let length = socklen_t(MemoryLayout<sockaddr_un>.size)
        address.sun_len = UInt8(length)
        address.sun_family = sa_family_t(AF_UNIX)
        let name = Array(path.path.utf8) + [0]
        guard name.count <= MemoryLayout.size(ofValue: address.sun_path) else { return -1 }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: name) }
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { operation($0, length) }
        }
    }

    private static func authenticate(_ fd: Int32) throws {
        var uid: uid_t = 0
        var gid: gid_t = 0
        var flag: Int32 = 1
        var timeout = timeval(tv_sec: 15, tv_usec: 0)
        guard fcntl(fd, F_SETFD, FD_CLOEXEC) == 0,
              getpeereid(fd, &uid, &gid) == 0, uid == geteuid(),
              setsockopt(
                  fd,
                  SOL_SOCKET,
                  SO_NOSIGPIPE,
                  &flag,
                  socklen_t(MemoryLayout<Int32>.size),
              ) ==
              0,
              setsockopt(
                  fd,
                  SOL_SOCKET,
                  SO_RCVTIMEO,
                  &timeout,
                  socklen_t(MemoryLayout<timeval>.size),
              ) == 0,
              setsockopt(
                  fd,
                  SOL_SOCKET,
                  SO_SNDTIMEO,
                  &timeout,
                  socklen_t(MemoryLayout<timeval>.size),
              ) == 0
        else { throw unavailable }
    }

    private static func send(_ data: Data, to fd: Int32) throws {
        try data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let count = Darwin.write(
                    fd,
                    bytes.baseAddress!.advanced(by: offset),
                    bytes.count - offset,
                )
                if count == -1, errno == EINTR {
                    continue
                }
                guard count > 0 else { throw unavailable }
                offset += count
            }
        }
        guard Darwin.shutdown(fd, SHUT_WR) == 0 else { throw unavailable }
    }

    private static func receive(from fd: Int32, limit: Int) throws -> Data {
        var data = Data()
        var bytes = [UInt8](repeating: 0, count: 8192)
        while true {
            let count = Darwin.read(fd, &bytes, bytes.count)
            if count == -1, errno == EINTR {
                continue
            }
            guard count >= 0, count + data.count <= limit else { throw unavailable }
            if count == 0 {
                return data
            }
            data.append(contentsOf: bytes.prefix(count))
        }
    }

    static func forward(_ command: LocalCommand, to path: URL) throws -> Data {
        try Installation.verifyDirectory(path.deletingLastPathComponent())
        let fd = try makeSocket()
        defer { close(fd) }
        guard withAddress(path, operation: { connect(fd, $0, $1) }) == 0 else { throw unavailable }
        try authenticate(fd)
        // Cold Git reads, storage scans and compaction can outlive the ordinary
        // socket timeout. Only extend the client wait for these replies.
        switch command {
            case .catalog, .storage, .cleanup:
                var timeout = timeval(tv_sec: 300, tv_usec: 0)
                guard setsockopt(
                    fd,
                    SOL_SOCKET,
                    SO_RCVTIMEO,
                    &timeout,
                    socklen_t(MemoryLayout<timeval>.size),
                ) == 0 else { throw unavailable }
            default: break
        }
        let request = Envelope(build: ReviewBuild.id, command: command)
        try send(JSONEncoder().encode(request), to: fd)
        switch try JSONDecoder().decode(
            Reply.self,
            from: receive(from: fd, limit: 48 * 1024 * 1024),
        ) {
            case let .success(data): return data
            case let .failure(message): throw HostProblem(message)
        }
    }

    func run(library: Library) async throws {
        // Serving a slow local pull request inline would prevent the owner
        // from revoking a device until the entire remote fetch finished.
        try await withThrowingDiscardingTaskGroup { group in
            while !Task.isCancelled {
                var pending = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
                let count = poll(&pending, 1, 0)
                if count == 0 {
                    try await Task.sleep(for: .milliseconds(80))
                    continue
                }
                if count < 0, errno == EINTR {
                    continue
                }
                guard count > 0 else { throw Self.unavailable }
                let fd = accept(descriptor, nil, nil)
                guard fd >= 0 else { throw Self.unavailable }
                do { try Self.authenticate(fd) }
                catch {
                    close(fd)
                    continue
                }
                group.addTask { await Self.handle(fd, library: library) }
            }
        }
    }

    private static func handle(_ fd: Int32, library: Library) async {
        defer { close(fd) }
        do {
            let reply: Reply
            do {
                let data = try Self.receive(from: fd, limit: 384 * 1024)
                let version = try JSONDecoder().decode(ProtocolVersion.self, from: data)
                guard version.build == ReviewBuild.id else {
                    throw HostProblem(
                        "API mismatch. Service \(ReviewBuild.id), command \(version.build). Install compatible tools.",
                    )
                }
                let envelope = try JSONDecoder().decode(Envelope.self, from: data)
                reply = try await .success(library.perform(envelope.command))
            } catch {
                reply = .failure(explanation(error))
            }
            try Self.send(JSONEncoder().encode(reply), to: fd)
        } catch {
            library.diagnostics.record(.commandFailed, .zero)
        }
    }
}
