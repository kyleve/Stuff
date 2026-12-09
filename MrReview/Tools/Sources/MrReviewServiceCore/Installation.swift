import CryptoKit
import Darwin
import Foundation
import MrReviewAPI
import NIOSSL

struct HostProblem: Error, Sendable {
    let message: String

    init(_ message: String) {
        self.message = message
    }
}

func hex(_ bytes: some Sequence<UInt8>) -> String {
    bytes.map { String(format: "%02x", $0) }.joined()
}

func digest(_ data: Data) -> String {
    hex(SHA256.hash(data: data))
}

func secret() -> String {
    hex((0 ..< 32).map { _ in UInt8.random(in: .min ... .max) })
}

/// The lock sits outside the disposable generation. A reset cannot unlink an
/// active lock and let a second process acquire a new one at the same path.
struct Installation: Sendable {
    let checkout: URL
    let home: URL
    var generation: URL {
        home.appending(path: "registration")
    }

    var store: URL {
        generation.appending(path: "reviews.store")
    }

    var socket: URL {
        // Darwin limits Unix socket paths to 103 bytes. Never truncate two
        // long checkout paths into the same control endpoint. Resolve after
        // lock() creates the directory. Before creation, a symlinked parent
        // such as /tmp can resolve differently for the owner and its clients.
        URL(
            filePath: "/private/tmp/mr-review-\(getuid())-\(digest(Data(home.resolvingSymlinksInPath().path.utf8)).prefix(32))/control",
        )
    }

    init(checkout: URL, parent: URL) {
        self.checkout = checkout.resolvingSymlinksInPath().standardizedFileURL
        home = parent.resolvingSymlinksInPath().standardizedFileURL
            .appending(path: digest(Data(self.checkout.path.utf8)))
    }

    static func secureDirectory(_ url: URL) throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: url.path) {
            try fm.createDirectory(
                at: url,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700],
            )
        }
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_uid == getuid(),
              (info.st_mode & S_IFMT) == S_IFDIR, info.st_mode & 0o077 == 0
        else { throw HostProblem("Private state must be an owner-only directory.") }
    }

    func lock() throws -> Ownership? {
        try Self.secureDirectory(home)
        let fd = Darwin.open(
            home.appending(path: "owner.lock").path,
            O_RDWR | O_CREAT | O_CLOEXEC | O_NOFOLLOW,
            0o600,
        )
        guard fd >= 0 else { throw HostProblem("Cannot open the service lock.") }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            let busy = errno == EWOULDBLOCK
            close(fd)
            if busy {
                return nil
            }
            throw HostProblem("Cannot acquire the service lock.")
        }
        return Ownership(fd: fd)
    }

    func reset(holding _: Ownership) throws {
        try ClearanceReports.reset(home: home)
        try AgentBindings(self).reset()
        let fm = FileManager.default
        let retiring = home.appending(path: "retiring")
        if fm.fileExists(atPath: retiring.path) {
            try fm.removeItem(at: retiring)
        }
        if fm.fileExists(atPath: generation.path) {
            try Self.secureDirectory(generation)
            try fm.moveItem(at: generation, to: retiring)
            try fm.removeItem(at: retiring)
        }
    }

    func open(holding _: Ownership, register: Bool) throws -> Identity {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: home.appending(path: "retiring").path) else {
            throw HostProblem(
                "Reset was interrupted. Finish with reset --confirm before continuing.",
            )
        }
        let stamp = generation.appending(path: "build")
        if !fm.fileExists(atPath: generation.path) {
            guard register
            else {
                throw HostProblem(
                    "No registration. Start ./mr-review serve in the intended checkout first.",
                )
            }
            try Self.secureDirectory(generation)
            try Identity.generate(in: generation)
            try Data(ReviewBuild.id.utf8).write(to: stamp, options: .atomic)
        }
        try Self.secureDirectory(generation)
        guard (try? Data(contentsOf: stamp)) == Data(ReviewBuild.id.utf8) else {
            throw HostProblem(
                "This private installation belongs to another build or setup failed. Use the matching build or explicitly reset after saving private work.",
            )
        }
        return try Identity(directory: generation)
    }
}

final class Ownership: Sendable {
    private let fd: Int32
    fileprivate init(fd: Int32) {
        self.fd = fd
    }

    deinit { close(fd) }
}

struct Identity: Sendable {
    let certificate: NIOSSLCertificate
    let key: NIOSSLPrivateKey
    let fingerprint: String

    init(directory: URL) throws {
        guard let leaf = try NIOSSLCertificate
            .fromPEMFile(directory.appending(path: "identity.pem").path).first
        else { throw HostProblem("Missing TLS identity.") }
        certificate = leaf
        key = try NIOSSLPrivateKey(
            file: directory.appending(path: "identity.key").path,
            format: .pem,
        )
        fingerprint = try digest(Data(certificate.toDERBytes()))
    }

    static func generate(in directory: URL) throws {
        // Use the system TLS tool with a fixed configuration, independent of
        // the checkout and the operator's OpenSSL configuration.
        let config = directory.appending(path: "certificate.conf")
        let source = """
        [req]
        prompt = no
        distinguished_name = subject
        x509_extensions = leaf
        [subject]
        CN = 127.0.0.1
        [leaf]
        subjectAltName = IP:127.0.0.1
        basicConstraints = critical,CA:FALSE
        keyUsage = critical,digitalSignature,keyEncipherment
        extendedKeyUsage = serverAuth
        """
        try Data(source.utf8).write(to: config, options: .atomic)
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/openssl")
        process.currentDirectoryURL = directory
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": directory.path]
        process.arguments = [
            "req",
            "-x509",
            "-newkey",
            "rsa:2048",
            "-nodes",
            "-sha256",
            "-days",
            "365",
            "-config",
            config.path,
            "-keyout",
            "identity.key",
            "-out",
            "identity.pem",
        ]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0
        else { throw HostProblem("Failed to create the loopback TLS identity.") }
    }
}
