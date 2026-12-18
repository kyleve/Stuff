import CryptoKit
import Darwin
import Foundation
import MrReviewAPI
import MrReviewDocuments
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

/// The installation lock outlives both review resets and API upgrades.
struct Installation: Sendable {
    let checkout: URL
    let home: URL
    var generation: URL {
        home.appending(path: "registration")
    }

    var store: URL {
        generation.appending(path: "trust.store")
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
        try verifyDirectory(url)
    }

    static func verifyDirectory(_ url: URL) throws {
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_uid == getuid(),
              (info.st_mode & S_IFMT) == S_IFDIR, info.st_mode & 0o077 == 0
        else { throw HostProblem("Private state must be an owner-only directory.") }
    }

    func lock() throws -> Ownership? {
        try Self.secureDirectory(home)
        let path = home.appending(path: "owner.lock").path
        let flags = O_RDWR | O_CLOEXEC | O_NOFOLLOW
        let created = Darwin.open(path, flags | O_CREAT | O_EXCL, 0o600)
        let fd = created < 0 && errno == EEXIST ? Darwin.open(path, flags) : created
        guard fd >= 0 else { throw HostProblem("Cannot open the service lock.") }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            let busy = errno == EWOULDBLOCK
            close(fd)
            if busy {
                return nil
            }
            throw HostProblem("Cannot acquire the service lock.")
        }
        let lock = Ownership(fd: fd)
        if created >= 0 {
            // Checkout commands can record these before the first serve.
            // A missing registration in an established home must never look
            // like permission to create an empty delivery journal.
            let existing = try FileManager.default.contentsOfDirectory(atPath: home.path)
            if Set(existing).isSubset(of: [
                "owner.lock",
                "agents",
                "clearance",
                "observed-reviews",
            ]) {
                try Self.unregistered.write(to: pin, options: .withoutOverwriting)
            }
        }
        return lock
    }

    private static let unregistered = Data("awaiting first registration".utf8)
    private var pin: URL {
        home.appending(path: "identity.pin")
    }

    private func requirePin(_ expected: Data) throws {
        guard (try? Data(contentsOf: pin)) == expected else {
            throw HostProblem(
                "Missing or mismatched installation identity. Keep the home intact. Recover the original registration and verify its grants and GitHub delivery records before serving.",
            )
        }
    }

    private var stamp: URL {
        generation.appending(path: "build")
    }

    func checkoutIdentity(_ identity: Identity) throws -> String {
        try PlanLibrary(root: checkout).checkoutIdentity + ":" + identity.fingerprint
    }

    private func verify(api: String) throws -> Identity {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: home.appending(path: "retiring").path),
              fm.fileExists(atPath: generation.path)
        else {
            throw HostProblem(
                "No usable registration. Start the service in the intended checkout or recover the original home.",
            )
        }
        try Self.secureDirectory(generation)
        let actual = try String(contentsOf: stamp, encoding: .utf8)
        guard actual == api else {
            throw HostProblem(
                "API mismatch. Registration \(actual), expected \(api). Use matching tools. Keep the private home intact.",
            )
        }
        guard fm.fileExists(atPath: store.path) else {
            throw HostProblem(
                "Protected registration missing. Do not recreate grants or restore older credentials. Check the installation and preserve its home.",
            )
        }
        let identity = try Identity(directory: generation)
        try requirePin(Data(identity.fingerprint.utf8))
        return identity
    }

    /// Only an explicit stopped-service upgrade may advance the API. Decode
    /// the registration and its snapshot with the new executable first.
    func upgrade(from api: String, holding _: Ownership) throws {
        // Older decoders may ignore newer delivery holds or revocations. A
        // successful decode alone cannot establish that a downgrade is safe.
        guard let source = ReviewBuild.number(api), source >= 13,
              let destination = ReviewBuild.number(ReviewBuild.id), destination >= source
        else {
            throw HostProblem(
                "Cannot upgrade a legacy, unknown or newer API in place. Keep the registration intact and use matching tools.",
            )
        }
        let identity = try verify(api: api)
        _ = try Checkpoints(url: store, checkout: checkoutIdentity(identity))
        try Data(ReviewBuild.id.utf8).write(to: stamp, options: .atomic)
    }

    func open(holding _: Ownership, register: Bool) throws -> Identity {
        let fm = FileManager.default
        if register, !fm.fileExists(atPath: generation.path) {
            try requirePin(Self.unregistered)
            guard !fm.fileExists(atPath: home.appending(path: "retiring").path) else {
                throw HostProblem(
                    "An earlier reset was interrupted. Preserve the home and use its original tools.",
                )
            }
            try Self.secureDirectory(generation)
            try Identity.generate(in: generation)
            let identity = try Identity(directory: generation)
            _ = try Checkpoints(
                url: store,
                checkout: checkoutIdentity(identity),
                createIfMissing: true,
            )
            try Data(ReviewBuild.id.utf8).write(to: stamp, options: .atomic)
            try Data(identity.fingerprint.utf8).write(to: pin, options: .atomic)
        }
        return try verify(api: ReviewBuild.id)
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
