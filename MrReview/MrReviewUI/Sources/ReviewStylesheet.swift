import BroadwayCore
import BroadwayUI
import SwiftUI

/// Scale the system text roles so Dynamic Type, Bold Text and platform font
/// metrics continue to apply. The smallest labels keep an 11-point base.
enum ReviewFont {
    static let bodyScale: CGFloat = 14.0 / 17.0
    static let body = Font.body.scaled(by: bodyScale)
    static let headline = Font.headline.scaled(by: bodyScale)
    static let subheadline = Font.subheadline.scaled(by: 12.0 / 15.0)
    static let callout = Font.callout.scaled(by: 13.0 / 16.0)
    static let footnote = Font.footnote.scaled(by: 11.0 / 13.0)
    static let caption = Font.caption.scaled(by: 11.0 / 12.0)
    static let title = Font.title.scaled(by: 24.0 / 28.0)
    static let title2 = Font.title2.scaled(by: 19.0 / 22.0)
    static let serifBody = Font.system(.body, design: .serif).scaled(by: bodyScale)
    static let serifCallout = Font.system(.callout, design: .serif).scaled(by: 13.0 / 16.0)
    static let serifLargeTitle = Font.system(.largeTitle, design: .serif).scaled(by: 32.0 / 34.0)
}

struct ReadingTheme: BTheme {
    static let defaultValue = ReadingTheme()
    var paragraphSpacing: CGFloat = 4
    var markInset: CGFloat = 13
    var size = ReadingSize.standard
}

struct MrReviewStylesheet: BStylesheet {
    struct Reader: Equatable {
        var inset: CGFloat = 23
        var spacing: CGFloat = 16
        var paragraphSpacing = ReadingTheme.defaultValue.paragraphSpacing
        var paper = Color(red: 1, green: 0.996, blue: 0.98)
        var type = ReadingType()
        var width: CGFloat {
            type.width
        }

        var body: Font {
            type.body
        }

        var lineSpacing: CGFloat {
            type.lineSpacing
        }

        var subheading = ReviewFont.headline
        var code: Font {
            type.code
        }

        var codeFill = Color(.secondarySystemBackground)
        var radius: CGFloat = 10
        var figureAspect: CGFloat = 16 / 9
        var maxFigureHeight: CGFloat = 470
        var animateNavigation = true
    }

    struct Mark: Equatable {
        var tint = Color(.systemIndigo)
        var fill = Color(.systemIndigo).opacity(0.085)
        var ruleWidth: CGFloat = 2
        var actionSize: CGFloat = 44
        var badgeInset: CGFloat = 7
        var inset = ReadingTheme.defaultValue.markInset
        var label = ReviewFont.caption.weight(.semibold)
    }

    struct Sidebar: Equatable {
        var spacing: CGFloat = 2
        var radius: CGFloat = 9
        var rowInset: CGFloat = 1
        var selection = Color(red: 0.08, green: 0.36, blue: 0.73)
        var selectedText = Color.white
        var titleLines: Int? = 2
        var detailLines: Int? = 2
        var searchInset: CGFloat = 8
        var searchRadius: CGFloat = 10
        var searchSpacing: CGFloat = 10
    }

    var sidebar = Sidebar()

    struct DecisionBar: Equatable {
        var useMenu = false
        var inset: CGFloat = 8
    }

    var decisionBar = DecisionBar()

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
        var inset: CGFloat = 18
        var gap: CGFloat = 24
        var lineSpacing: CGFloat = 4
        var quoteInset: CGFloat = 12
        var ruleWidth: CGFloat = 3
        var editorRadius: CGFloat = 14
        var outlineWidth: CGFloat = 1
        var background = Color(.secondarySystemBackground).opacity(0.45)
        var outline = Color(.separator)
        var passageRule = Color(.systemOrange)
        var codeRule = Color.secondary
        var stackSendActions = false
    }

    struct Launch: Equatable {
        var width: CGFloat = 440
        var splitWidth: CGFloat = 700
        var secondary = Color.primary.opacity(0.70)
        var coverFraction: CGFloat = 0.43
        var paper = Color(red: 1, green: 0.988, blue: 0.96)
        var largeArt = CGSize(width: 184, height: 167)
        var smallArt = CGSize(width: 105, height: 95)
        var largeTitle = Font.system(size: 45, design: .serif)
        var smallTitle = ReviewFont.serifLargeTitle
        var gap: CGFloat = 8
        var radius: CGFloat = 15
        var rowInset: CGFloat = 13
        var iconWidth: CGFloat = 22
        var codeRadius: CGFloat = 10
        var codeHeight: CGFloat = 48
        var inset: CGFloat = 22
        var spacing: CGFloat = 18
    }

    struct Strip: Equatable {
        var height: CGFloat = 7
        var selectedHeight: CGFloat = 10
        var railHeight: CGFloat = 4
        var drawingHeight: CGFloat = 24
        var titleWidth: CGFloat = 212
        var labelGap: CGFloat = 4
        var gap: CGFloat = 3
        var pin = Color.blue
        var reviewed = Color(.systemMint).mix(with: .primary, by: 0.28)
        var remaining = Color.secondary.opacity(0.34)
        var current = Color.blue.opacity(0.24)
        var inlineSpacing: CGFloat = 16
        var target: CGFloat = 44
        var distinguishReviewed = false
        var largeText = false

        /// Give dense comparisons the whole row sooner. Individual files can
        /// still share a point, in which case the reader offers a chooser.
        func minimumWidth(for stops: Int) -> CGFloat {
            max(210, CGFloat(stops) * 5)
        }

        var previewInset: CGFloat = 10
    }

    var strip = Strip()

    struct Diff: Equatable {
        var marker = Color.blue
        var minimumSplitWidth: CGFloat = 820
        var imageHeight: CGFloat = 380
        var critical = Color.orange.opacity(0.2)
        var thumbnailHeight: CGFloat = 120
        var added = Color.green.opacity(0.10)
        var removed = Color.red.opacity(0.09)
        var plus = Color(red: 0.10, green: 0.41, blue: 0.23)
        var minus = Color(red: 0.62, green: 0.21, blue: 0.18)
        var fileSpacing: CGFloat = 26
        var lineInset: CGFloat = 3
        var lineLabel = ReviewFont.footnote
        var minimumGutterWidth: CGFloat = 32
        var columnSpacing: CGFloat = 5
        var showChangeMarkers = false
        var lineNumberTargetHeight: CGFloat = 18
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
        reader.type = .init(size: theme.size, category: traits.contentSizeCategory)
        diff.lineLabel = ReviewFont.footnote.scaled(by: max(10.0 / 11.0, theme.size.scale))
        strip.distinguishReviewed = traits.accessibility.shouldDifferentiateWithoutColor
        diff.showChangeMarkers = traits.accessibility.shouldDifferentiateWithoutColor
        launch.largeTitle = .system(
            size: BScaledDimension
                .value(45, relativeTo: .largeTitle, category: traits.contentSizeCategory),
            design: .serif,
        )
        launch.codeHeight = max(
            48,
            BScaledDimension.value(40, relativeTo: .title2, category: traits.contentSizeCategory),
        )
        // Keep the line-number button tall enough to select as its glyph gets smaller.
        diff.lineNumberTargetHeight = BScaledDimension.value(
            diff.lineNumberTargetHeight,
            relativeTo: .footnote,
            category: traits.contentSizeCategory,
        )
        if traits.mode == .dark {
            launch.paper = Color(red: 0.145, green: 0.142, blue: 0.13)
            strip.remaining = Color.secondary.opacity(0.60)
            strip.current = Color.blue.opacity(0.52)
            diff.plus = Color(red: 0.51, green: 0.86, blue: 0.61)
            diff.minus = Color(red: 1, green: 0.60, blue: 0.55)
            reader.paper = Color(red: 0.095, green: 0.094, blue: 0.09)
        }
        if traits.accessibility.isDarkerSystemColorsEnabled {
            launch.secondary = .primary
            sidebar.selection = Color(red: 0.04, green: 0.25, blue: 0.55)
            reader.paper = Color(.systemBackground)
            mark.ruleWidth = 5
            mark.tint = .primary
        }
        if traits.contentSizeCategory.isAccessibilitySize {
            strip.largeText = true
            launch.splitWidth = .infinity
            discussion.stackSendActions = true
            decisionBar.useMenu = true
            sidebar.titleLines = nil
            sidebar.detailLines = nil
            columns.minimumReader = 600
            columns.navigator = 310
            columns.wideNavigator = 390
            diff.minimumSplitWidth = .infinity
            diff.lineInset = 5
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
        font(ReviewFont.body)
            .broadwayRoot(themes: themes)
    }
}
