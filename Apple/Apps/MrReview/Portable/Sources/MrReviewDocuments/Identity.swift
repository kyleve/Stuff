import Foundation
#if canImport(CryptoKit)
    import CryptoKit
#else
    import COpenSSL
#endif

public enum DocumentError: Error, LocalizedError, Sendable {
    case invalid(String)

    public var errorDescription: String? {
        switch self {
            case let .invalid(reason): reason
        }
    }
}

enum Identity {
    static func digest(_ data: Data) -> String {
        #if canImport(CryptoKit)
            let bytes = Array(SHA256.hash(data: data))
        #else
            var bytes = [UInt8](repeating: 0, count: Int(SHA256_DIGEST_LENGTH))
            data.withUnsafeBytes { raw in
                _ = SHA256(raw.bindMemory(to: UInt8.self).baseAddress, raw.count, &bytes)
            }
        #endif
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    /// Length prefixes separate adjacent fields even if a filename contains delimiters.
    static func key(_ fields: [String]) -> String {
        var data = Data()
        for field in fields {
            withUnsafeBytes(of: UInt64(field.utf8.count).bigEndian) { data.append(contentsOf: $0) }
            data.append(contentsOf: field.utf8)
        }
        return digest(data)
    }
}
