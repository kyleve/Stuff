import SwiftUI
import WhereCore

/// One region row in manual-day and relabel forms.
struct RegionToggleRow: View {
    @Bindable var item: RegionToggleItem

    var body: some View {
        Toggle(isOn: $item.isOn) {
            Label {
                Text(item.region.localizedName)
            } icon: {
                RegionPickerIcon(region: item.region)
            }
        }
    }
}

#if DEBUG
    #Preview { RegionToggleExample() }

    private struct RegionToggleExample: View {
        var body: some View {
            Form {
                RegionToggleRow(item: RegionToggleItem(region: .california, isOn: true))
                RegionToggleRow(item: RegionToggleItem(region: .newYork, isOn: false))
            }
            .whereBroadwayRoot()
        }
    }
#endif
