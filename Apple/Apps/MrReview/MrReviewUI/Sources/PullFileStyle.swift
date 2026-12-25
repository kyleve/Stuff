import BroadwayCore
import SwiftUI

extension MrReviewStylesheet {
    struct Files: Equatable {
        struct Layout: Equatable {
            var inset: CGFloat = 7
            var indent: CGFloat = 14
            var depthLimit = 5
            var gap: CGFloat = 5
            var icon: CGFloat = 15
            var chevron: CGFloat = 10
            var radius: CGFloat = 7
            var row: CGFloat = 44
            var folderExtra: CGFloat = 0
            var guideOrigin: CGFloat {
                inset + chevron / 2
            }

            var barOrigin: CGFloat {
                guideOrigin + indent * CGFloat(depthLimit) + 3
            }

            func offset(_ depth: Int) -> CGFloat {
                inset + indent * CGFloat(min(depth, depthLimit))
            }
        }

        struct Rail: Equatable {
            var layout = Layout(
                inset: 2,
                indent: 6,
                depthLimit: 2,
                gap: 1,
                icon: 14,
                chevron: 9,
                radius: 5,
            )
            var barHeight: CGFloat = 8
            var barRadius: CGFloat = 2
            var minimumMark: CGFloat = 2
            var indicatorWidth: CGFloat = 13
            var flagGap: CGFloat = 2
            var focusDot: CGFloat = 5
            var selectionWidth: CGFloat = 3
            var added = Color(red: 0.098, green: 0.525, blue: 0.388)
            var deleted = Color(red: 0.875, green: 0.447, blue: 0.412)
            var differentiate = false
            var mutedOpacity = 0.65
            var guideOpacity = 0.65
            var flagFont = Font.system(size: 10, weight: .medium)
            var countFont = Font.system(size: 11, weight: .medium).monospacedDigit()
        }

        var tree = Layout(inset: 6, gap: 4)
        var rail = Rail()
        var stacked = false
        var critical = Color(red: 0.66, green: 0.32, blue: 0)
        var tint = Color(red: 0.07, green: 0.37, blue: 0.74)
        var highlight = Color(red: 0.9, green: 0.94, blue: 1)
        var guide = Color.primary.opacity(0.18)
        var guideWidth: CGFloat = 1
        var sectionGap: CGFloat = 8
        var numberWidth: CGFloat = 22
        var label = ReviewFont.callout
        var detail = ReviewFont.subheadline.monospacedDigit()
        var criticalMark = Font.system(size: 7, weight: .bold)
        var tooltipInset: CGFloat = 12

        init() {
            #if targetEnvironment(macCatalyst)
                tree.row = 29
                tree.folderExtra = 2
                rail.layout.row = 22
                rail.layout.folderExtra = 3
            #endif
        }

        mutating func resolve(_ context: SlicingContext) {
            let traits = context.traits
            rail.differentiate = traits.accessibility.shouldDifferentiateWithoutColor
            stacked = traits.contentSizeCategory.isAccessibilitySize
            if stacked {
                tree.depthLimit = 3
                tree.row = 44
                rail.layout.row = 44
                rail.barHeight = 12
            }
            if traits.mode == .dark {
                critical = Color(red: 1, green: 0.72, blue: 0.43)
                tint = Color(red: 0.52, green: 0.74, blue: 1)
                highlight = Color(red: 0.10, green: 0.24, blue: 0.41)
                rail.added = Color(red: 0.37, green: 0.82, blue: 0.65)
                rail.deleted = Color(red: 0.98, green: 0.54, blue: 0.5)
            }
            if traits.accessibility.isDarkerSystemColorsEnabled {
                guide = Color.primary.opacity(0.55)
                critical = .primary
                tint = .primary
            }
        }

        subscript(rail compact: Bool) -> Layout {
            compact ? rail.layout : tree
        }
    }
}
