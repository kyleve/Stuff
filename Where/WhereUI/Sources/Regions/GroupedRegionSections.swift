import RegionKit
import SwiftUI

/// The manual-day form and planning picker share tracked, suggested, and remaining
/// regions. Each caller supplies its row and the source of its suggestions.
///
/// Empty upper groups are omitted, and "More regions" opens expanded when
/// there's nothing above it (so the list never appears fully collapsed). The
/// grouping's membership is stable, so rows never jump as they're toggled.
struct GroupedRegionSections<Row: View>: View {
    let grouping: RegionGrouping
    var suggestedTitle: LocalizedStringResource = .regionGroupUsedThisYear
    /// An optional footer under the "Your regions" section (the manual-day form
    /// uses it to explain additive union; the picker leaves it `nil`).
    var yoursFooter: String?
    @ViewBuilder var row: (Region) -> Row

    var body: some View {
        if !grouping.primary.isEmpty {
            PrimaryRegionsSection(regions: grouping.primary, footer: yoursFooter, row: row)
        }

        if !grouping.suggested.isEmpty {
            Section(String(localized: suggestedTitle)) {
                ForEach(grouping.suggested, id: \.self, content: row)
            }
        }

        MoreRegionsDisclosure(grouping: grouping, row: row)
    }
}

private struct PrimaryRegionsSection<Row: View>: View {
    let regions: [Region]
    let footer: String?
    @ViewBuilder let row: (Region) -> Row

    var body: some View {
        Section {
            ForEach(regions, id: \.self, content: row)
        } header: {
            Text(String(localized: .regionGroupYours))
        } footer: {
            if let footer {
                Text(footer)
            }
        }
    }
}

private struct MoreRegionsDisclosure<Row: View>: View {
    let grouping: RegionGrouping
    @State private var isExpanded: Bool
    @ViewBuilder let row: (Region) -> Row

    init(grouping: RegionGrouping, @ViewBuilder row: @escaping (Region) -> Row) {
        self.grouping = grouping
        _isExpanded = State(initialValue: grouping.hasNoGroupsBeforeOther)
        self.row = row
    }

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $isExpanded) {
                ForEach(grouping.other, id: \.self, content: row)
            } label: {
                Text(String(localized: .regionGroupMore))
            }
        } footer: {
            EuropeanBoundaryCredit(
                regions: grouping.primary + grouping.suggested + (isExpanded ? grouping.other : []),
            )
        }
    }
}

#if DEBUG
    #Preview { GroupedRegionsExample() }

    private struct GroupedRegionsExample: View {
        var body: some View {
            Form {
                GroupedRegionSections(
                    grouping: RegionGrouping(
                        available: [.california, .newYork, .ontario, .france, .other],
                        primary: [.california, .newYork],
                        suggested: [.ontario],
                    ),
                    yoursFooter: nil,
                ) { region in
                    Text(region.localizedName)
                }
            }
            .whereBroadwayRoot()
        }
    }
#endif
