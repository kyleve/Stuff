import BroadwayCore
import BroadwayUI
import SwiftUI

struct ReadingTheme: BTheme {
    static let defaultValue = ReadingTheme()
    var paragraphSpacing: CGFloat = 4
    var markInset: CGFloat = 13
}

struct MrReviewStylesheet: BStylesheet {
    struct Reader: Equatable {
        var width: CGFloat = 740
        var inset: CGFloat = 23
        var spacing: CGFloat = 16
        var paragraphSpacing = ReadingTheme.defaultValue.paragraphSpacing
        var body = Font.body
        var title = Font.system(.largeTitle, design: .serif, weight: .bold)
        var heading = Font.title2.bold()
        var subheading = Font.headline
        var code = Font.callout.monospaced()
        var codeFill = Color(.secondarySystemBackground)
        var radius: CGFloat = 10
        var maxFigureHeight: CGFloat = 470
        var animateNavigation = true
    }

    struct Mark: Equatable {
        var tint = Color(.systemIndigo)
        var fill = Color(.systemIndigo).opacity(0.085)
        var ruleWidth: CGFloat = 3
        var inset = ReadingTheme.defaultValue.markInset
        var label = Font.caption.weight(.semibold)
    }

    struct Columns: Equatable {
        // Reserve readable space for the diff before allocating either list.
        var minimumReader: CGFloat = 480
        var inbox: CGFloat = 265
        var navigator: CGFloat = 255
        var wideNavigator: CGFloat = 330
    }

    struct Discussion: Equatable {
        var fill = Color(.systemYellow).opacity(0.23)
        var selectedFill = Color(.systemYellow).opacity(0.52)
        var marginWidth: CGFloat = 370
    }

    struct Launch: Equatable {
        var width: CGFloat = 490
        var inset: CGFloat = 22
        var spacing: CGFloat = 18
    }

    struct Diff: Equatable {
        var track: CGFloat = 6
        var marker = Color.blue
        var touchHeight: CGFloat = 34
        var minimumSplitWidth: CGFloat = 820
        var imageHeight: CGFloat = 380
        var critical = Color.orange.opacity(0.2)
        var thumbnailHeight: CGFloat = 120
        var added = Color.green.opacity(0.13)
        var removed = Color.red.opacity(0.13)
        var gutter: CGFloat = 48
        var margin: CGFloat = 14
    }

    var columns = Columns()
    var diff = Diff()
    var reader = Reader()
    var mark = Mark()
    var discussion = Discussion()
    var launch = Launch()
    static let `default` = MrReviewStylesheet()

    init() {}

    init(context: SlicingContext) throws {
        let theme = context.themes[ReadingTheme.self]
        reader.paragraphSpacing = theme.paragraphSpacing
        mark.inset = theme.markInset
        let traits = context.traits
        if traits.accessibility.isDarkerSystemColorsEnabled {
            mark.ruleWidth = 5
            mark.tint = .primary
        }
        if traits.contentSizeCategory.isAccessibilitySize {
            columns.minimumReader = 600
            columns.navigator = 310
            columns.wideNavigator = 390
            diff.minimumSplitWidth = .infinity
            diff.gutter = 84
            reader.inset = 13
            mark.inset = min(mark.inset, 9)
        }
        reader.animateNavigation = !traits.accessibility.isReduceMotionEnabled
    }
}

extension EnvironmentValues {
    var reviewStyle: MrReviewStylesheet {
        bContext.stylesheet(MrReviewStylesheet.self, fallback: .default)
    }
}

extension View {
    func reviewRoot(themes: BThemes = BThemes()) -> some View {
        broadwayRoot(themes: themes)
    }
}
