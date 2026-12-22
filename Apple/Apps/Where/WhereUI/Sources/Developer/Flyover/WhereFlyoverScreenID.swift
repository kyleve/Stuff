#if DEBUG
    /// Session-only Flyover identity derived from the represented screen type.
    struct WhereFlyoverScreenID: Hashable, CustomStringConvertible {
        private let value: Value
        private let typeName: String
        private let explicitExportIdentifier: String?

        init(_ screenType: Any.Type, exportIdentifier: String? = nil) {
            value = .screen(ObjectIdentifier(screenType))
            typeName = String(reflecting: screenType)
            explicitExportIdentifier = exportIdentifier
        }

        init(_ screenType: Any.Type, in contextType: Any.Type) {
            value = .contextual(
                screen: ObjectIdentifier(screenType),
                context: ObjectIdentifier(contextType),
            )
            typeName = "\(String(reflecting: screenType)) in \(String(reflecting: contextType))"
            explicitExportIdentifier = nil
        }

        var description: String {
            typeName
        }

        var exportIdentifier: String {
            explicitExportIdentifier ?? typeName
        }

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.value == rhs.value
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(value)
        }

        private enum Value: Hashable {
            case screen(ObjectIdentifier)
            case contextual(screen: ObjectIdentifier, context: ObjectIdentifier)
        }
    }
#endif
