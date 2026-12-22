import Foundation
import WhereCore

extension WhereTheme {
    public var title: String {
        switch self {
            case .standard: String(localized: .themeStandardTitle)
            case .alternate: String(localized: .themeAlternateTitle)
            case .subway: String(localized: .themeSubwayTitle)
        }
    }
}
