import Foundation
@testable import MrReviewServiceCore

extension WorldDirectory {
    /// Only the HTTP router runs in this process. A disposable key and certificate still
    /// let the real pairing code bind the registration to a unique identity.
    func identity() throws -> Identity {
        let keys = url.appending(path: "identity")
        try FileManager.default.createDirectory(
            at: keys,
            withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700],
        )
        let source = """
        [req]
        prompt = no
        distinguished_name = subject
        [subject]
        CN = 127.0.0.1
        """
        try Data(source.utf8).write(to: keys.appending(path: "tls.conf"))
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/openssl")
        process.arguments = [
            "req",
            "-x509",
            "-newkey",
            "rsa:2048",
            "-nodes",
            "-sha256",
            "-days",
            "1",
            "-config",
            "tls.conf",
            "-keyout",
            "identity.key",
            "-out",
            "identity.pem",
        ]
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": keys.path, "TMPDIR": keys.path]
        process.currentDirectoryURL = keys
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try runHelper(process)
        guard process.terminationStatus == 0 else { throw WorldDirectory.Failure.identity }
        return try Identity(directory: keys)
    }
}
