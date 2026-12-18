import CryptoKit
import Foundation
import MrReviewAPI
import Security

public enum ReviewClientError: Error, Equatable {
    case invalidPairing
    case invalidCode
    case rejected
    case unavailable
    case invalidResponse
    case changed
    case replacedStore
    case storageFormat
    case superseded
    case differentBuild(String)
    case keychain(OSStatus)
    case server(Int)
}

extension ReviewPairing {
    static func parse(_ text: String) throws -> Self {
        guard text.utf8.count < 4096 else { throw ReviewClientError.invalidPairing }
        let pairing: Self
        do {
            pairing = try JSONDecoder().decode(Self.self, from: Data(text.utf8))
        } catch {
            throw ReviewClientError.invalidPairing
        }
        return try pairing.validated()
    }

    func validated() throws -> Self {
        guard token.utf8.count == 64,
              token.utf8.allSatisfy({ (48 ... 57).contains($0) || (97 ... 102).contains($0) })
        else { throw ReviewClientError.invalidPairing }
        return self
    }

    /// Re-pairing at the same port must never reopen a previous grant's offline copy.
    var trustScope: String {
        SHA256.hash(data: Data("\(server.address)\n\(token)".utf8)).hex
    }

    /// Every persisted queue and cached result is bound to both stores. A pending
    /// replacement cannot expose either the old queue or work under its successor.
    var scope: String {
        trustScope + "/" + generation.service.uuidString + "/" + generation.device.uuidString
            + (pendingDevice.map { "/pending/" + $0.uuidString } ?? "")
    }

    func preparingReset() -> Self {
        // A replacement acknowledgement can be lost. No ordinary request can
        // use that replacement until the acknowledgement and snapshot are saved.
        Self(
            server: server,
            token: token,
            generation: generation,
            pendingDevice: pendingDevice ?? UUID(),
        )
    }
}

extension SHA256.Digest {
    var hex: String {
        map { String(format: "%02x", $0) }.joined()
    }
}

protocol PairingVault: Sendable {
    func load() throws -> ReviewPairing?
    func replace(with value: ReviewPairing?) throws
}

struct KeychainVault: PairingVault {
    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "com.stuff.mrreview",
            kSecAttrAccount as String: "paired-service",
            kSecUseDataProtectionKeychain as String: true,
        ]
    }

    func load() throws -> ReviewPairing? {
        var request = query
        request[kSecReturnData as String] = true
        var value: CFTypeRef?
        let result = SecItemCopyMatching(request as CFDictionary, &value)
        if result == errSecItemNotFound {
            return nil
        }
        guard result == errSecSuccess else { throw ReviewClientError.keychain(result) }
        guard let bytes = value as? Data else { throw ReviewClientError.invalidPairing }
        return try ReviewPairing.parse(String(decoding: bytes, as: UTF8.self))
    }

    func replace(with value: ReviewPairing?) throws {
        guard let value else {
            let result = SecItemDelete(query as CFDictionary)
            guard result == errSecSuccess || result == errSecItemNotFound else {
                throw ReviewClientError.keychain(result)
            }
            return
        }
        let attributes: [String: Any] = try [
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: JSONEncoder().encode(value),
        ]
        var result = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if result == errSecItemNotFound {
            result = SecItemAdd(
                query.merging(attributes) { _, value in value } as CFDictionary,
                nil,
            )
        }
        guard result == errSecSuccess else { throw ReviewClientError.keychain(result) }
    }
}
