import BroadwayCore
import BroadwayUI
import SwiftUI

/// Scale the system text roles so Dynamic Type, Bold Text and platform font
/// metrics continue to apply. The smallest labels keep an 11-point base.
enum ReviewFont {
    static let bodyScale: CGFloat = 14.0 / 17.0
    // Shared hierarchy for the library, navigator and discussion cards. Keep
    // control labels and document text on their own scales.
    static let cardTitle = Font.title2.bold()
    static let sectionTitle = Font.title3.bold().scaled(by: 19.0 / 20.0)
    static let subject = Font.callout.weight(.semibold)
    static let body = Font.body.scaled(by: bodyScale)
    static let headline = Font.headline.scaled(by: bodyScale)
    static let subheadline = Font.subheadline.scaled(by: 12.0 / 15.0)
    static let callout = Font.callout.scaled(by: 13.0 / 16.0)
    static let footnote = Font.footnote.scaled(by: 11.0 / 13.0)
    static let caption = Font.caption.scaled(by: 11.0 / 12.0)
    static let title = Font.title.scaled(by: 24.0 / 28.0)
    static let title2 = Font.title2.scaled(by: 19.0 / 22.0)
    static let serifBody = Font.system(.body, design: .serif).scaled(by: bodyScale)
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
        var paper = Deck().surface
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

        var codeFill = Deck().soft
        var radius: CGFloat = 10
        var figureAspect: CGFloat = 16 / 9
        var maxFigureHeight: CGFloat = 470
        var animateNavigation = true
    }

    struct Mark: Equatable {
        var tint = Color(red: 0.33, green: 0.24, blue: 0.78)
        var fill = Color(.systemIndigo).opacity(0.085)
        var ruleWidth: CGFloat = 3
        var actionSize: CGFloat = 44
        var badgeInset: CGFloat = 7
        var inset = ReadingTheme.defaultValue.markInset
        var label = ReviewFont.subheadline.weight(.semibold)
    }

    struct Version: Equatable {
        var width: CGFloat = 360
        var inset: CGFloat = 18
        var sectionGap: CGFloat = 14
        var rowGap: CGFloat = 8
        var labelGap: CGFloat = 4
        var rowHeight: CGFloat = 40
        var listHeight: CGFloat = 320
    }

    var version = Version()

    struct Settings: Equatable {
        var foreground = Color.white
        var size: CGFloat = 29
        var radius: CGFloat = 7
        var symbolSize: CGFloat = 15
        var subtitleSpacing: CGFloat = 2
        var windowSize = CGSize(width: 920, height: 650)
        var minimumWindowSize = CGSize(width: 800, height: 480)
        var minimumListWidth: CGFloat = 280
        var detailWidth: CGFloat = 320
        var highlight = Color.accentColor.opacity(0.25)
        var flash: Animation? = .easeInOut(duration: 0.4)
        var flashDuration = Duration.seconds(1)
    }

    var settings = Settings()

    #if DEBUG
        struct Recording: Equatable {
            var gap: CGFloat = 8
            var rowGap: CGFloat = 4
            var inset: CGFloat = 14
            var stepWidth: CGFloat = 48
            var minimumLane: CGFloat = 165
            var minimumTarget: CGFloat = 44
            var selected = Color.accentColor.opacity(0.12)
            var failure = Color(.systemOrange).opacity(0.14)
            var failureInk = Color(
                red: 0.64,
                green: 0.20,
                blue: 0.12,
            )
            var wideLayout = true
        }

        var recording = Recording()
    #endif

    struct Sidebar: Equatable {
        var heading = ReviewFont.cardTitle
        var sectionTitle = ReviewFont.sectionTitle
        var subject = ReviewFont.subject
        var previewTitle = Font.title3.bold()
        var spacing: CGFloat = 2
        var radius: CGFloat = 12
        var rowInset: CGFloat = 1
        var rowHorizontal: CGFloat = 16
        var rowSpacing: CGFloat = 10
        var gap: CGFloat = 5
        var indicatorSpacing: CGFloat = 12
        var selection = Color(red: 0.08, green: 0.36, blue: 0.73)
        var selectedText = Color.white
        var selectionBorder: CGFloat = 0
        var titleLines: Int? = 2
        var detailLines: Int? = 2
        var searchInset: CGFloat = 8
        var searchRadius: CGFloat = 10
        var searchSpacing: CGFloat = 10
    }

    var sidebar = Sidebar()
    var files = Files()

    struct Navigator: Equatable {
        var switchFont = ReviewFont.footnote.weight(.semibold)
        var switchIcon = Font.system(size: 14, weight: .medium)
        var inset: CGFloat = 5
        var spacing: CGFloat = 3
        var radius: CGFloat = 8
        var target: CGFloat = 44
        var headerHeight: CGFloat = 58
        var iconOnly = false
        var tooltip = BTooltipStyle()

        @MainActor mutating func resolve(_ context: SlicingContext, deck: Deck) {
            iconOnly = context.traits.contentSizeCategory.isAccessibilitySize
            tooltip = BTooltipStyle(context: context)
            tooltip.geometry.maximumWidth = iconOnly ? 350 : 284
            tooltip.geometry.cornerRadius = 12
            tooltip.geometry.tipHeight = 7
            tooltip.geometry.tipHalfWidth = 9
            tooltip.surface.fill = .opaque(deck.surface)
            tooltip.surface.ambient = .init(color: .black.opacity(0.12), radius: 10, offset: 4)
        }
    }

    var navigation = Navigator()

    struct Deck: Equatable {
        var compact = false
        var maximumLibraryWidth: CGFloat = 640
        var inset: CGFloat = 4
        var gap: CGFloat = 6
        var edge: CGFloat = 22
        var minimumSide: CGFloat = 300
        var radius: CGFloat = 12
        var shadowRadius: CGFloat = 5
        var shadow = Color.black.opacity(0.10)
        var background = Color(red: 0.89, green: 0.903, blue: 0.935)
        var surface = Color.white
        var ink = Color(red: 0.105, green: 0.11, blue: 0.14)
        var muted = Color(red: 0.365, green: 0.38, blue: 0.44)
        var edgeInk = Color.black.opacity(0.07)
        var keyline: CGFloat = 0.5
        var soft = Color(red: 0.949, green: 0.953, blue: 0.973)
        var parkedScale: CGFloat = 0.96
        var parallax: CGFloat = 0.16
        var gripWidth: CGFloat = 3
        var gripHeight: CGFloat = 34
        var settle: Animation? = .snappy(duration: 0.3)
    }

    var deck = Deck()

    struct PaneHeader: Equatable {
        var target: CGFloat = 44
        var cornerInset: CGFloat = 16
        var statusClearance: CGFloat = 12
        var gap: CGFloat = 8
        var leading: CGFloat = 18
        var trailing: CGFloat = 6
        var symbolGap: CGFloat = 6
        var ruleWidth: CGFloat = 2
        var ruleInset: CGFloat = 4
        var font = ReviewFont.body.weight(.semibold)
        var icon = Font.system(size: 16, weight: .medium)
        var separator = Font.system(size: 10, weight: .semibold)
        var compactIcons = false
    }

    var paneHeader = PaneHeader()

    struct Breakdown: Equatable {
        var stacksRows = false
        var secondary = Color(red: 0.39, green: 0.39, blue: 0.43)
        var inset: CGFloat = 18
        var top: CGFloat = 26
        var bottom: CGFloat = 8
        var sectionGap: CGFloat = 18
        var cellInset: CGFloat = 13
        var columnGap: CGFloat = 20
        var headerHeight: CGFloat = 36
        var rowHeight: CGFloat = 40
        var radius: CGFloat = 20
        var noteGap: CGFloat = 9
        var noteInset: CGFloat = 8
        var initialHeight: CGFloat = 520
    }

    var breakdown = Breakdown()

    struct FloatingCapsule: Equatable {
        var margin: CGFloat = 12
        var clearance: CGFloat = 8
        var rim: CGFloat = 6
        var endInset: CGFloat = 20
        var gap: CGFloat = 8
        var labelGap: CGFloat = 2
        var target: CGFloat = 44
    }

    var floatingCapsule = FloatingCapsule()

    struct Notice: Equatable {
        var stacksActions = false
        var ink = Color(red: 0.44, green: 0.25, blue: 0.035)
        var fill = Color(red: 1, green: 0.95, blue: 0.85)
        var opacity = 0.89
        var highlight = 0.10
        var inset: CGFloat = 15
        var radius: CGFloat = 20
        var vertical: CGFloat = 2
        var buttonInset: CGFloat = 13
        var animation: Animation? = .easeOut(duration: 0.18)
    }

    var notice = Notice()

    struct DecisionBar: Equatable {
        var useMenu = false
        var pathWidth: CGFloat = 152
        var maximumWidth: CGFloat = 620
    }

    var decisionBar = DecisionBar()

    struct Columns: Equatable {
        // Reserve readable space for the diff before allocating either list.
        var minimumReader: CGFloat = 480
        var inbox: CGFloat = 265
        var navigator: CGFloat = 312
        var wideNavigator: CGFloat = 370
        var rail: CGFloat = 64
        // The rail is opt-in on phones. Preserve space for the filename,
        // navigation arrows and the compact review action menu beside it.
        var minimumRailReader: CGFloat = 236
    }

    struct Discussion: Equatable {
        var fill = Color(.systemYellow).opacity(0.23)
        var selectedFill = Color(.systemYellow).opacity(0.52)
        var marginWidth: CGFloat = 370
        var lineSpacing: CGFloat = 4
        var quoteInset: CGFloat = 12
        var ruleWidth: CGFloat = 3
        var passageRule = Color(.systemOrange)
        var codeRule = Color.secondary
        var stackSendActions = false
    }

    struct IconPreview: Equatable {
        var size: CGFloat = 76
        var gap: CGFloat = 16
        var dark = false
    }

    var iconPreview = IconPreview()

    struct Launch: Equatable {
        var width: CGFloat = 440
        var splitWidth: CGFloat = 700
        var secondary = Color.primary.opacity(0.70)
        var coverFraction: CGFloat = 0.43
        var paper = Color(red: 1, green: 0.988, blue: 0.96)
        var largeIconSize: CGFloat = 167
        var smallIconSize: CGFloat = 95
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
        var height: CGFloat = 6
        var selectedHeight: CGFloat = 8
        var decisionFillHeight: CGFloat = 3
        var minimumActiveWidth: CGFloat = 50
        var selectionAnimation: Animation? = .easeInOut(duration: 0.24)
        var markerDiameter: CGFloat {
            height * 0.8
        }

        var titleWidth: CGFloat = 212
        var titleFont = ReviewFont.subject
        var detailFont = ReviewFont.subheadline
        var titleInset: CGFloat = 7
        var arrowFont = ReviewFont.subheadline.weight(.medium)
        var labelGap: CGFloat = 4
        var minimumFileWidth: CGFloat = 5
        var gap: CGFloat = 1
        var pageGap: CGFloat = 3
        var pin = Color(red: 0.05, green: 0.39, blue: 0.83)
        var reviewed = Color(red: 0.02, green: 0.49, blue: 0.38)
        var remaining = Color(red: 0.85, green: 0.87, blue: 0.91)
        var current = Color(red: 0.76, green: 0.87, blue: 1)
        var inlineSpacing: CGFloat = 10
        var target: CGFloat = 44
        var distinguishReviewed = false
        var largeText = false

        /// Give plans with many pages the whole row sooner.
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
        // The critical-review highlight sits behind both unified and split changes.
        var added = Color(red: 0.09, green: 0.72, blue: 0.36).opacity(0.11)
        var removed = Color(red: 0.96, green: 0.23, blue: 0.29).opacity(0.11)
        var plus = Color(red: 0.10, green: 0.41, blue: 0.23)
        var minus = Color(red: 0.62, green: 0.21, blue: 0.18)
        var groupTitle = ReviewFont.subject
        var fileTitle = Font.headline.bold()
        var directory = ReviewFont.body
        var fileSpacing: CGFloat = 20
        var fileInset: CGFloat = 10
        var pillGap: CGFloat = 5
        var pillInset: CGFloat = 10
        var signatureGap: CGFloat = 8
        var headingGap: CGFloat = 6
        var lineInset: CGFloat = 3
        var lineLabel = ReviewFont.footnote
        var minimumGutterWidth: CGFloat = 32
        var columnSpacing: CGFloat = 10
        var tableColumnEms: CGFloat = 7
        var showChangeMarkers = false
        var lineNumberTargetHeight: CGFloat = 18
        var margin: CGFloat = 14
    }

    var columns = Columns()
    var diff = Diff()
    var syntax = Syntax()
    var reader = Reader()
    var mark = Mark()
    var discussion = Discussion()
    var gallery = GitHubGalleryStyle()
    var launch = Launch()
    static let `default` = MrReviewStylesheet()

    init() {}

    init(context: SlicingContext) throws {
        let theme = context.themes[ReadingTheme.self]
        reader.paragraphSpacing = theme.paragraphSpacing
        mark.inset = theme.markInset
        let traits = context.traits
        deck.compact = traits.horizontalSizeClass == .compact
        if deck.compact {
            deck.inset = 2
            deck.edge = 13
            deck.gap = 4
        }
        reader.type = .init(size: theme.size, category: traits.contentSizeCategory)
        diff.fileTitle = diff.fileTitle.scaled(by: theme.size.scale)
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
        if traits.accessibility.isReduceMotionEnabled {
            notice.animation = nil
        }
        if traits.accessibility.isReduceTransparencyEnabled {
            notice.opacity = 1
        }
        if traits.mode == .dark {
            notice.fill = Color(red: 0.24, green: 0.18, blue: 0.10)
            notice.ink = Color(red: 1, green: 0.83, blue: 0.56)
            deck.background = Color(red: 0.10, green: 0.105, blue: 0.13)
            deck.surface = Color(red: 0.135, green: 0.14, blue: 0.157)
            deck.soft = Color(red: 0.19, green: 0.195, blue: 0.22)
            deck.ink = Color(red: 0.96, green: 0.96, blue: 0.97)
            deck.muted = Color(red: 0.72, green: 0.74, blue: 0.79)
            deck.edgeInk = Color.white.opacity(0.12)
            diff.added = Color(red: 0.02, green: 0.77, blue: 0.36).opacity(0.16)
            diff.removed = Color(red: 1, green: 0.22, blue: 0.32).opacity(0.17)
            strip.pin = Color(red: 0.38, green: 0.72, blue: 1)
            strip.reviewed = Color(.systemMint)
            breakdown.secondary = Color(red: 0.76, green: 0.76, blue: 0.80)
            #if DEBUG
                recording.failureInk = Color(red: 1, green: 0.72, blue: 0.49)
            #endif
            settings.foreground = .black
            iconPreview.dark = true
            syntax = Syntax(dark: true)
            launch.paper = Color(red: 0.145, green: 0.142, blue: 0.13)
            mark.tint = Color(red: 0.72, green: 0.67, blue: 1)
            mark.fill = Color(.systemIndigo).opacity(0.20)
            strip.remaining = Color(red: 0.32, green: 0.335, blue: 0.37)
            strip.current = Color(red: 0.13, green: 0.30, blue: 0.52)
            diff.plus = Color(red: 0.51, green: 0.86, blue: 0.61)
            diff.minus = Color(red: 1, green: 0.60, blue: 0.55)
        }
        if traits.accessibility.isDarkerSystemColorsEnabled ||
            traits.accessibility.shouldDifferentiateWithoutColor
        {
            sidebar.selectionBorder = 2
        }
        if traits.accessibility.isDarkerSystemColorsEnabled {
            breakdown.secondary = .primary
            launch.secondary = .primary
            sidebar.selection = Color(red: 0.04, green: 0.25, blue: 0.55)
            deck.surface = Color(.systemBackground)
            deck.ink = .primary
            deck.muted = .primary
            deck.keyline = 1
            deck.edgeInk = Color.primary.opacity(0.45)
            strip.remaining = Color.secondary
            strip.pin = .primary
            mark.ruleWidth = 5
            mark.tint = .primary
        }
        reader.paper = deck.surface
        reader.codeFill = deck.soft
        if traits.contentSizeCategory.isAccessibilitySize {
            #if DEBUG
                recording.wideLayout = false
            #endif
            paneHeader.compactIcons = true
            breakdown.stacksRows = true
            strip.largeText = true
            launch.splitWidth = .infinity
            discussion.stackSendActions = true
            gallery.columns = 1
            decisionBar.useMenu = true
            notice.stacksActions = true
            sidebar.titleLines = nil
            sidebar.detailLines = nil
            columns.minimumReader = 600
            columns.minimumRailReader = 344
            columns.navigator = 330
            columns.wideNavigator = 390
            diff.minimumSplitWidth = .infinity
            diff.lineInset = 5
            reader.inset = 13
            mark.inset = min(mark.inset, 9)
        }
        if traits.accessibility.isReduceMotionEnabled {
            deck.settle = nil
            deck.parkedScale = 1
            deck.parallax = 0
            settings.flash = nil
            strip.selectionAnimation = nil
        }
        reader.animateNavigation = !traits.accessibility.isReduceMotionEnabled
        files.resolve(context)
        navigation.resolve(context, deck: deck)
    }
}

@MainActor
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
