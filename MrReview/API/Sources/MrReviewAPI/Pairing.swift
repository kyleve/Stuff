import Foundation

/// A local operator issues this credential once. Pin the SHA-256 digest of the
/// complete leaf certificate (DER) before sending the bearer token.
public struct ReviewPairing: Codable, Equatable, Sendable {
    public let endpoint: URL
    public let fingerprint: String
    public let token: String

    public init(endpoint: URL, fingerprint: String, token: String) {
        self.endpoint = endpoint
        self.fingerprint = fingerprint
        self.token = token
    }
}
