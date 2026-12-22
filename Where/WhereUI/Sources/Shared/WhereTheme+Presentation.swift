import WhereCore

extension WhereTheme {
    var detail: String {
        switch self {
            case .standard: String(localized: .themeStandardDetail)
            case .alternate: String(localized: .themeAlternateDetail)
            case .subway: String(localized: .themeSubwayDetail)
        }
    }
}
