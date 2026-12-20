import BroadwayCore
import SwiftUI

extension WhereStylesheet {
    struct TileWall: Equatable {
        let tile: Color
        let grout: Color
        let height: CGFloat
    }

    struct Mosaic: Equatable {
        let field: MatteSurface.Fill
        let border: TintAdjustment
        let borderWidth: CGFloat
        let letterPitch: CGFloat
        let minimumPitch: CGFloat
        let usesNativeName: Bool
        let mapSize: CGSize
        let silhouette: CardStyle.RegionShape.Artwork
    }
}

/// Subway uses Flat's opaque finishes around the station tablets. Only the
/// Locations wall and primary cards need tilework.
enum WhereSubwayTheme {
    static func overrides(traits: BTraits, base: WhereStylesheet) -> WhereThemeOverrides {
        var result = WhereFlatTheme.overrides(traits: traits, base: base)
        let contrast = traits.accessibility.isDarkerSystemColorsEnabled
        let mode = traits.mode
        result.wall = .init(
            tile: BModeVarying(
                light: Color(red: 0.92, green: 0.91, blue: 0.87),
                dark: Color(red: 0.135, green: 0.145, blue: 0.16),
            )[mode],
            grout: BModeVarying(light: Color(white: 0.62), dark: Color(white: 0.04))[mode],
            height: 36,
        )
        let field = WhereStylesheet.MatteSurface.Fill(
            base: Color(red: 0.045, green: 0.065, blue: 0.105),
            tintMix: contrast ? 0.12 : 0.26,
        )
        let ivory = contrast ? Color.white : Color(red: 1, green: 0.955, blue: 0.85)
        let surface = WhereStylesheet.MatteSurface(
            fill: field,
            outline: .init(opacity: 0.45, width: 1),
            shadow: .init(color: .black.opacity(0.26), radius: 3, offsetY: 2),
            pressedTintOpacity: 0.18,
        )
        func variant(compact: Bool) -> WhereThemeOverrides.Card.Variant {
            .init(
                surface: .matte(surface),
                contentTint: .init(color: ivory, fraction: 1),
                cornerRadius: 3,
                mosaic: .init(
                    field: field,
                    border: .init(color: field.base, fraction: 0.23),
                    borderWidth: compact ? 8 : 12,
                    letterPitch: compact ? 1.8 : 2.8,
                    minimumPitch: compact ? 1 : 1.6,
                    usesNativeName: traits.contentSizeCategory.isAccessibilitySize,
                    mapSize: compact ? CGSize(width: 44, height: 36) : CGSize(
                        width: 60,
                        height: 46,
                    ),
                    silhouette: .init(
                        center: CGPoint(x: 0.5, y: 0.5),
                        extent: CGSize(width: 1, height: 1),
                        scale: 0.95,
                        fillOpacity: 0.28,
                        stroke: .init(opacity: 0.82, width: 1),
                    ),
                ),
            )
        }
        result.card.regular = variant(compact: false)
        result.card.compact = variant(compact: true)
        return result
    }
}
