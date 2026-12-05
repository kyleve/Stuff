import RegionKit
import SwiftUI

/// The standalone viewer has no Settings screen. Link directly to the same
/// release, attribution and reuse terms that Where offers in About.
struct EuropeanBoundaryCredit: View {
    let regions: [Region]
    var compact = false

    private let credit = "© OpenStreetMap contributors · Overture Maps · ODbL 1.0"

    var body: some View {
        if let source = RegionDataSource.europeanBoundaries,
           !Set(source.regions).isDisjoint(with: regions),
           let url = source.databaseURL
        {
            Link(destination: url) {
                Text(verbatim: compact ? "© OSM" : credit)
            }
            .accessibilityLabel(Text(verbatim: credit))
            .font(.caption)
            .multilineTextAlignment(.center)
        }
    }
}

#if DEBUG
    #Preview("European boundaries") {
        EuropeanBoundaryCredit(regions: [.france])
            .whereBroadwayRoot()
    }
#endif
