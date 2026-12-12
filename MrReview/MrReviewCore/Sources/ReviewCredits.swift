import CreditKit
import Foundation

public enum ReviewCredits {
    /// The full notices are immutable for this installation. Decode only on first use.
    public static let bundled = Result { try load(from: .main) }

    public static func load(from bundle: Bundle) throws -> AttributionManifest {
        try AttributionManifest.load(from: bundle, resource: "attribution")
    }
}
