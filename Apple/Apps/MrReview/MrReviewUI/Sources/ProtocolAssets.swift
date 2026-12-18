import CreditKit
import CryptoKit
import Foundation

enum ProtocolAssets {
    struct Inventory: Decodable {
        let format: Int
        let scripts: [String: String]
        let credits: [SoftwareCredit]
    }

    static let release = Result { () throws -> Inventory in
        let bytes = try data("inventory.json")
        let inventory = try JSONDecoder().decode(Inventory.self, from: bytes)
        guard inventory.format == 1 else { throw CocoaError(.fileReadCorruptFile) }
        return inventory
    }

    static let scripts = Result { () throws -> [String] in
        let inventory = try release.get()
        return try ["d3-selection.min.js", "dagre.min.js", "protocol.js"].map { name in
            let bytes = try data(name)
            let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            guard inventory.scripts[name] == digest, let script = String(
                data: bytes,
                encoding: .utf8,
            )
            else { throw CocoaError(.fileReadCorruptFile) }
            return script
        }
    }

    private static func data(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(
            forResource: name,
            withExtension: nil,
            subdirectory: "ProtocolAssets",
        )
        else { throw CocoaError(.fileNoSuchFile) }
        return try Data(contentsOf: url)
    }
}
