import CreditKit
import Foundation

struct DriveGuide {
    let atlas: StreetAtlas
    let credits: String

    init(survey: Survey, folder: URL) throws {
        atlas = try StreetAtlas(survey: survey)
        let sources = try ["Credits.txt", "Three.txt"].map {
            try String(contentsOf: folder.appending(path: $0), encoding: .utf8)
        }
        let report = try AttributionManifest.decode(
            from: Data(contentsOf: folder.appending(path: "attribution.json")),
        )
        let libraries = report.credits(ofKind: .library).map { credit in
            [
                "\(credit.name) \(credit.version)",
                credit.homepageURL?.absoluteString,
                credit.license.name,
                credit.license.text,
            ].compactMap(\.self).joined(separator: "\n")
        }
        credits = (sources + libraries).joined(separator: "\n\n")
    }
}
