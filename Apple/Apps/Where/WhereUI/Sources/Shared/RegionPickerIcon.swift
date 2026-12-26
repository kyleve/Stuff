import BroadwayUI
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
        let icon = picker.icon
        Group {
            if region == .other {
                Text(regionStyles.style(for: region).emoji)
                    .frame(minWidth: icon.size, minHeight: icon.size)
            } else {
                let tint = draftTint ?? regionStyles.style(for: region).tint
                RegionPickerSilhouette(region: region)
                    .frame(width: icon.size, height: icon.size)
                    .background(
                        tint.mix(with: .black, by: picker.backgroundDarkening),
                        in: icon.shape,
                    )
                    // Dark-mode tints such as coral can be too pale behind white artwork.
                    .environment(\.colorScheme, .light)
                    .bMode(.light)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct RegionPickerSilhouette: View {
    let region: Region
    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.regionOutlinePathCache) private var cache
    @State private var artwork = RegionArtworkModel<Region, Path>()

    var body: some View {
        let picker = stylesheet.regionPicker
        let path = cache?.cachedPickerPath(for: region) ?? artwork.artwork(for: region)
        Group {
            if let path, !path.isEmpty {
                RegionOutlineArtwork(path: path, tint: .white, style: picker.silhouette)
            } else {
                let size = picker.icon.size * picker.silhouette.scale
                Image(systemSymbol: .map)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .foregroundStyle(.white)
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
