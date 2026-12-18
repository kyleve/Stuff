import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore
import WherePresentation

/// Editor for one region's look: color, emoji, and icon grids picked from the
/// predefined `RegionAppearanceCatalog`, above a live `RegionSummaryCard`
/// preview that reflects the in-progress appearance. The caller owns the draft.
struct RegionAppearanceEditor<SectionStyle: ViewModifier>: WhereScreen {
    let region: Region
    @Binding var appearance: RegionAppearance
    let sectionStyle: SectionStyle

    init(
        region: Region,
        appearance: Binding<RegionAppearance>,
        sectionStyle: SectionStyle = EmptyModifier(),
    ) {
        self.region = region
        _appearance = appearance
        self.sectionStyle = sectionStyle
    }

    /// Matches the Locations card's live sheen response while this editor is
    /// visible; the card uses its static pose until the first sample arrives.
    @State private var tilt = TiltProvider()
    @State private var inkChange: RegionInkChange?

    @Environment(\.stylesheet) private var stylesheet

    var contentPadding: WhereContentPadding {
        .none
    }

    var content: some View {
        VStack(spacing: stylesheet.spacing.xLarge) {
            RegionAppearanceCardPreview(
                region: region,
                appearance: appearance,
                tilt: tilt,
                inkChange: inkChange,
            )

            RegionAppearanceSection(
                title: String(localized: .regionCustomizeColor),
            ) {
                RegionColorChoices(selected: appearance.color) { token in
                    guard let change = RegionInkChange(from: appearance.color, to: token)
                    else { return }
                    inkChange = change
                    appearance.color = token
                }
            }
            .modifier(sectionStyle)
            RegionAppearanceSection(
                title: String(localized: .regionCustomizeEmoji),
                sample: appearance,
            ) {
                RegionEmojiChoices(appearance: $appearance)
            }
            .modifier(sectionStyle)
            RegionAppearanceSection(
                title: String(localized: .regionCustomizeSymbol),
                sample: appearance,
            ) {
                RegionSymbolChoices(appearance: $appearance)
            }
            .modifier(sectionStyle)
        }
        .padding(stylesheet.spacing.large)
        .observesTilt(tilt, enabled: stylesheet.card.regular.surface.usesReflection)
    }
}

private struct RegionAppearanceCardPreview: View {
    @Environment(\.stylesheet) private var stylesheet
    let region: Region
    let appearance: RegionAppearance
    let tilt: TiltProvider
    let inkChange: RegionInkChange?

    var body: some View {
        GlassEffectContainer(spacing: stylesheet.spacing.xxLarge) {
            RegionSummaryCard(
                regionDays: RegionDays(region: region, days: 128),
                caption: WhereFormat.regionCustomizeSubtitle(region: region.localizedName),
                renderPurpose: .appearancePreview,
                previewInk: inkChange,
                tilt: tilt,
                styleOverride: RegionStyle(appearance),
            )
        }
    }
}

private struct RegionAppearanceSection<Content: View>: View {
    @Environment(\.stylesheet) private var stylesheet
    let title: String
    var sample: RegionAppearance?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.medium) {
            if let sample {
                RegionSealHeading(title: title, appearance: sample)
            } else {
                Text(title).font(.headline)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GlyphSelectionBackground: View {
    let isSelected: Bool
    let style: WhereStylesheet.RegionPickerStyle

    var body: some View {
        RoundedRectangle(cornerRadius: style.glyphCornerRadius, style: .continuous)
            .fill(isSelected
                ? Color.accentColor.opacity(style.glyphSelectedBackgroundOpacity)
                : Color(.secondarySystemBackground))
            .overlay {
                RoundedRectangle(cornerRadius: style.glyphCornerRadius, style: .continuous)
                    .strokeBorder(
                        Color.accentColor,
                        lineWidth: isSelected ? style.glyphSelectionStrokeWidth : 0,
                    )
            }
    }
}

private struct RegionColorChoices: View {
    @Environment(\.stylesheet) private var stylesheet
    let selected: RegionColorToken
    let select: (RegionColorToken) -> Void

    private var style: WhereStylesheet.RegionPickerStyle {
        stylesheet.regionPicker
    }

    private var colorColumns: [GridItem] {
        [GridItem(
            .adaptive(minimum: style.colorSwatchMinWidth),
            spacing: stylesheet.spacing.medium,
        )]
    }

    var body: some View {
        LazyVGrid(columns: colorColumns, spacing: stylesheet.spacing.medium) {
            ForEach(RegionAppearanceCatalog.colors, id: \.self) { token in
                RegionColorButton(selected: selected, select: select, token: token, style: style)
            }
        }
    }
}

private struct RegionEmojiButton: View {
    @Binding var appearance: RegionAppearance
    let emoji: String
    let style: WhereStylesheet.RegionPickerStyle

    var body: some View {
        let isSelected = appearance.emoji == emoji
        Button {
            appearance.emoji = emoji
        } label: {
            Text(emoji)
                .font(.system(size: style.emojiFontSize))
                .frame(width: style.glyphTileSize, height: style.glyphTileSize)
                .background(GlyphSelectionBackground(isSelected: isSelected, style: style))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct RegionEmojiChoices: View {
    @Environment(\.stylesheet) private var stylesheet
    @Binding var appearance: RegionAppearance

    private var style: WhereStylesheet.RegionPickerStyle {
        stylesheet.regionPicker
    }

    private var glyphColumns: [GridItem] {
        [GridItem(.adaptive(minimum: style.glyphTileMinWidth), spacing: stylesheet.spacing.small)]
    }

    var body: some View {
        LazyVGrid(columns: glyphColumns, spacing: stylesheet.spacing.small) {
            ForEach(RegionAppearanceCatalog.emojis, id: \.self) { emoji in
                RegionEmojiButton(appearance: $appearance, emoji: emoji, style: style)
            }
        }
    }
}

private struct RegionSymbolButton: View {
    @Binding var appearance: RegionAppearance
    let symbol: RegionSymbol
    let style: WhereStylesheet.RegionPickerStyle

    var body: some View {
        let isSelected = appearance.symbolName == symbol
        Button {
            appearance.symbolName = symbol
        } label: {
            Image(systemSymbol: symbol.sfSymbol)
                .font(.system(size: style.symbolFontSize))
                .foregroundStyle(appearance.color.color)
                .frame(width: style.glyphTileSize, height: style.glyphTileSize)
                .background(GlyphSelectionBackground(isSelected: isSelected, style: style))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(symbol.rawValue)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct RegionSymbolChoices: View {
    @Environment(\.stylesheet) private var stylesheet
    @Binding var appearance: RegionAppearance

    private var style: WhereStylesheet.RegionPickerStyle {
        stylesheet.regionPicker
    }

    private var glyphColumns: [GridItem] {
        [GridItem(.adaptive(minimum: style.glyphTileMinWidth), spacing: stylesheet.spacing.small)]
    }

    var body: some View {
        LazyVGrid(columns: glyphColumns, spacing: stylesheet.spacing.small) {
            ForEach(RegionAppearanceCatalog.symbols, id: \.self) { symbol in
                RegionSymbolButton(appearance: $appearance, symbol: symbol, style: style)
            }
        }
    }
}

#if DEBUG
    #Preview("Editor") {
        @Previewable @Bindable var draft = PreviewSupport.primaryRegionDraft()
        RegionAppearanceEditor(region: .california, appearance: $draft[appearanceFor: .california])
            .whereBroadwayRoot()
    }

#endif
