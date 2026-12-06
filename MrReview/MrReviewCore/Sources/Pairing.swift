import CryptoKit
import Foundation
import MrReviewAPI
import Security

public enum ReviewClientError: Error, Equatable {
    case invalidPairing
    case rejected
    case unavailable
    case invalidResponse
    case changed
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
        guard let parts = URLComponents(url: pairing.endpoint, resolvingAgainstBaseURL: false),
              parts.scheme == "https", parts.percentEncodedHost == "127.0.0.1",
              let port = parts.port, (1 ... 65535).contains(port),
              parts.path.isEmpty || parts.path == "/",
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              pairing.fingerprint.utf8.count == 64, pairing.fingerprint.allSatisfy(\.isHexDigit),
              (32 ... 256).contains(pairing.token.utf8.count),
              pairing.token.utf8.allSatisfy({ (33 ... 126).contains($0) })
        else { throw ReviewClientError.invalidPairing }
        return pairing
    }

    /// Re-pairing at the same port must never reopen a previous grant's offline copy.
    var scope: String {
        SHA256.hash(data: Data("\(fingerprint)\n\(token)".utf8)).hex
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
