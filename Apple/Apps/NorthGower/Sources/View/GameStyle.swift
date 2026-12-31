import BroadwayCore
import BroadwayUI
import SwiftUI

struct GameStyle: BStylesheet {
    var panel = Panel()
    var garage = Garage()
    var hud = HUD()
    var map = Map()
    var gauge = Gauge()
    var title = Font.system(.largeTitle, weight: .black).width(.compressed).italic()
    var eyebrow = Font.caption2.bold()
    var ink = Color(red: 0.065, green: 0.078, blue: 0.101)
    var orange = Color(red: 1, green: 0.48, blue: 0.18)
    var minimumTap: CGFloat = 44

    static let `default` = GameStyle()

    init() {}

    init(context: SlicingContext) {
        let traits = context.traits
        if traits.contentSizeCategory.isAccessibilitySize {
            panel.stacked = true
            panel.spacing = 12
            hud.symbolSize = 22
            hud.compact = true
            minimumTap = 54
        }
        if traits.accessibility.isReduceTransparencyEnabled {
            hud.glass = ink
            panel.shade = ink
            map.opacity = 1
        }
        if traits.accessibility.shouldDifferentiateWithoutColor {
            panel.markSelections = true
        }
    }

    struct Garage: Equatable {
        var route = Color(red: 0.93, green: 0.18, blue: 0.15)
        var maroon = Color(red: 0.447, green: 0.129, blue: 0.2)
        var gold = Color(red: 1, green: 0.878, blue: 0.612)
        var church = Color(red: 1, green: 0.57, blue: 0.18)
        var judah = Color(red: 0.094, green: 0.404, blue: 0.682)
        var third = Color(red: 0.8, green: 0.118, blue: 0.216)
        var compactModel = Font.system(.title3, weight: .black).width(.compressed).italic()
        var spotlight = Color(red: 0.29, green: 0.34, blue: 0.4)
        var model = Font.system(.title, weight: .black).width(.compressed).italic()
        var detail = Font.subheadline.weight(.semibold)
        var lineTop = Color(red: 0.26, green: 0.87, blue: 0.57)
        var lineBottom = Color(red: 1, green: 0.89, blue: 0.3)
        var width: CGFloat = 1030
        var previewHeight: CGFloat = 154
        var compactHeight: CGFloat = 94
        var spacing: CGFloat = 16
    }

    struct Panel: Equatable {
        var background = Color(red: 0.082, green: 0.097, blue: 0.125)
        var tile = Color(red: 0.138, green: 0.157, blue: 0.194)
        var selection = Color(red: 0.276, green: 0.168, blue: 0.124)
        var selectedText = Color(red: 1, green: 0.73, blue: 0.53)
        var border = Color.white.opacity(0.18)
        var shade = Color.black.opacity(0.51)
        var spacing: CGFloat = 8
        var margin: CGFloat = 20
        var radius: CGFloat = 12
        var markSelections = false
        var stacked = false
        var label = Font.subheadline.weight(.semibold)
    }

    struct HUD: Equatable {
        var glass = Color(red: 0.034, green: 0.047, blue: 0.066).opacity(0.77)
        var border = Color.white.opacity(0.36)
        var symbolSize: CGFloat = 18
        var highBeam = Color(red: 0.41, green: 0.8, blue: 1)
        var smallBadgeFont = Font.system(size: 22, weight: .black).width(.compressed).italic()
        var smallYearFont = Font.system(size: 14, weight: .heavy).width(.compressed).italic()
        var badgeFont = Font.system(size: 34, weight: .black).width(.compressed).italic()
        var yearFont = Font.system(size: 20, weight: .heavy).width(.compressed).italic()
        var readout = Font.subheadline.weight(.bold).monospacedDigit()
        var trackStreet = Font.system(.headline, weight: .black).width(.compressed).italic()
        var compact = false
    }

    struct Gauge: Equatable {
        var arc = Color(red: 0.94, green: 0.93, blue: 0.88)
        var warning = Color(red: 1, green: 0.31, blue: 0.27)
    }

    struct Map: Equatable {
        var opacity: Double = 0.91
        var night = Color(red: 0.11, green: 0.14, blue: 0.17)
        var creek = Color(red: 0.31, green: 0.68, blue: 0.83)
        var placePin = Color(red: 0.08, green: 0.39, blue: 0.69)
        var streamPin = Color(red: 0, green: 0.44, blue: 0.46)
        var road = Color(red: 0.91, green: 0.94, blue: 0.97)
    }
}

@MainActor
extension EnvironmentValues {
    var gameStyle: GameStyle {
        bContext.stylesheet(GameStyle.self, fallback: .default)
    }
}

extension View {
    func gameRoot() -> some View {
        broadwayRoot(themes: BThemes()).preferredColorScheme(.dark)
    }
}
