import Foundation

/// A private Serve hostname uses system HTTPS trust. Loopback uses the exact certificate
/// the owner copied from the local command. Neither route can silently switch trust modes.
public struct ReviewServer: Codable, Equatable, Sendable {
    public struct InvalidAddress: Error {}

    public let endpoint: URL
    public let fingerprint: String?

    public var address: String {
        if let fingerprint {
            return endpoint.absoluteString + "#" + fingerprint
        }
        return String(endpoint.absoluteString.dropFirst("https://".count))
    }

    public init(endpoint: URL, fingerprint: String? = nil) throws {
        guard endpoint.baseURL == nil,
              endpoint.scheme?.lowercased() == "https" else { throw InvalidAddress() }
        try self.init(address: endpoint.absoluteString + (fingerprint.map { "#" + $0 } ?? ""))
        guard self.fingerprint == fingerprint?.lowercased() else { throw InvalidAddress() }
    }

    public init(address: String) throws {
        guard address.utf8.allSatisfy({ $0 < 128 }) else { throw InvalidAddress() }
        let input = address.lowercased()
        let local = "https://127.0.0.1:"
        if input.hasPrefix(local) {
            let pieces = input.dropFirst(local.count).split(
                separator: "#",
                omittingEmptySubsequences: false,
            )
            guard pieces.count == 2, let port = UInt16(pieces[0]), port > 0,
                  String(port) == pieces[0], pieces[1].count == 64,
                  pieces[1].allSatisfy(\.isHexDigit),
                  let url = URL(string: local + String(port))
            else { throw InvalidAddress() }
            endpoint = url
            fingerprint = String(pieces[1])
            return
        }

        var host = input[...]
        if host.hasPrefix("https://") {
            host = host.dropFirst("https://".count)
        }
        if host.hasSuffix("/") {
            host = host.dropLast()
        }
        if host.hasSuffix(":443") {
            host = host.dropLast(4)
        }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count == 4, labels[2] == "ts", labels[3] == "net",
              labels.prefix(2).allSatisfy(Self.isLabel),
              let url = URL(string: "https://" + host)
        else { throw InvalidAddress() }
        endpoint = url
        fingerprint = nil
    }

    private static func isLabel(_ label: Substring) -> Bool {
        (1 ... 63).contains(label.count) && label.first != "-" && label.last != "-"
            && label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
    }

    public init(from decoder: Decoder) throws {
        try self.init(address: decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(address)
    }
}

public struct ReviewPairRequest: Codable, Equatable, Sendable {
    public let code: String
    public let deviceName: String

    public init(code: String, deviceName: String) {
        self.code = code
        self.deviceName = deviceName
    }

    public var isValid: Bool {
        code.utf8.count == 6 && code.utf8.allSatisfy { (48 ... 57).contains($0) }
            && deviceName.utf8.count <= 80
            && !deviceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && deviceName.unicodeScalars.allSatisfy {
                !CharacterSet.controlCharacters.contains($0) && !CharacterSet.newlines.contains($0)
            }
    }
}

/// A grant can outlive either store. Carry both identities through a request, including retries.
public struct ReviewGeneration: Codable, Equatable, Hashable, Sendable {
    public let service: UUID
    public let device: UUID

    public init(service: UUID, device: UUID) {
        self.service = service
        self.device = device
    }
}

/// A nil replacement asks for the current service generation. A device reset persists
/// the same predecessor and replacement until the mini acknowledges the transition.
public struct ReviewGenerationRequest: Codable, Equatable, Sendable {
    public let device: UUID
    public let replacement: UUID?

    public init(device: UUID, replacement: UUID? = nil) {
        self.device = device
        self.replacement = replacement
    }
}

public struct ReviewPairReceipt: Codable, Equatable, Sendable {
    public let token: String
    public let generation: ReviewGeneration

    public init(token: String, generation: ReviewGeneration) {
        self.token = token
        self.generation = generation
    }
}

/// Store this value in Keychain. A credential without its original store identities
/// cannot authorize replay. Decoding such a credential must fail without erasing it.
public struct ReviewPairing: Codable, Equatable, Sendable {
    public let server: ReviewServer
    public let token: String
    public let generation: ReviewGeneration
    public let pendingDevice: UUID?

    public var endpoint: URL {
        server.endpoint
    }

    public var fingerprint: String? {
        server.fingerprint
    }

    public init(
        server: ReviewServer,
        token: String,
        generation: ReviewGeneration,
        pendingDevice: UUID? = nil,
    ) {
        self.server = server
        self.token = token
        self.generation = generation
        self.pendingDevice = pendingDevice
    }
}
