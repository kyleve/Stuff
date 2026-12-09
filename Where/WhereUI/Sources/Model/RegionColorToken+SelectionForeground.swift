import SwiftUI
import WhereCore

extension RegionColorToken {
    /// Selection glyph color chosen for contrast against each swatch.
    var selectionForeground: Color {
        switch self {
            case .gold, .lime, .silver: .black
            case .coral: Color(uiColor: .systemBackground)
            case .orange, .indigo, .red, .blue, .teal, .green, .mint, .cyan,
                 .purple, .pink, .brown, .magenta, .slate, .charcoal: .white
        }
    }
}
