import RegionKit
import SFSafeSymbols
import SwiftUI
import WherePresentation

/// Keep the icon slot stable while a row loads or moves between search and selection.
struct RegionPickerIcon: View {
    let region: Region
    var draftTint: Color?

    @Environment(\.regionStyles) private var regionStyles
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let picker = stylesheet.regionPicker
        Group {
            if region == .other {
                Text(regionStyles.style(for: region).emoji)
            } else {
                RegionPickerSilhouette(
                    region: region,
                    tint: draftTint ?? regionStyles.style(for: region).tint,
                )
            }
        }
        .frame(width: picker.iconSize, height: picker.iconSize)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct RegionPickerSilhouette: View {
    let region: Region
    let tint: Color
    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.regionOutlinePathCache) private var cache
    @State private var artwork = RegionArtworkModel<Region, Path>()

    var body: some View {
        let path = cache?.cachedPickerPath(for: region) ?? artwork.artwork(for: region)
        Group {
            if let path, !path.isEmpty {
                RegionOutlineArtwork(
                    path: path,
                    tint: tint.mix(with: .primary, by: stylesheet.regionPicker.inkContrast),
                    style: stylesheet.regionPicker.silhouette,
                )
            } else {
                Image(systemSymbol: .map)
                    .foregroundStyle(.secondary)
            }
        }
        .regionArtworkTask(id: region, model: artwork) { cache in
            await cache.pickerPath(for: region)
        }
    }
}

#if DEBUG
    #Preview {
        HStack {
            RegionPickerIcon(region: .california)
            RegionPickerIcon(region: .ontario)
            RegionPickerIcon(region: .france)
            RegionPickerIcon(region: .other)
        }
        .whereBroadwayRoot()
    }
#endif
