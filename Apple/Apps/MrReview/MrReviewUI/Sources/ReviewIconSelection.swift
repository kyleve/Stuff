import Observation
import OSLog
import UIKit

/// One setting per installation. UIKit already persists the alternate icon,
/// and uses a nil name to restore the primary icon.
@MainActor
public protocol ReviewIconSetting: AnyObject {
    var supportsAlternateIcons: Bool { get }
    var alternateIconName: String? { get }
    var dockOnly: Bool { get }
    func setAlternateIconName(_ name: String?) async throws
}

extension ReviewIconSetting {
    public var dockOnly: Bool {
        false
    }
}

extension UIApplication: ReviewIconSetting {}

private let iconLog = Logger(subsystem: "com.stuff.mrreview", category: "icons")

public struct ReviewIconCatalog: Decodable, Sendable {
    struct Icon: Identifiable, Equatable, Decodable {
        struct ID: RawRepresentable, Hashable, Decodable {
            let rawValue: String
        }

        let id: ID
        let displayName: String
        let assetName: String
        let previewImageName: String

        /// Icon Composer exports standalone PNGs in a copied resource folder.
        /// A named SwiftUI image lookup only finds catalog entries on some platforms.
        @MainActor private static var images = [String: UIImage]()

        @MainActor func preview(dark: Bool) -> UIImage? {
            let name = imageName(dark: dark)
            if let cached = Self.images[name] {
                return cached
            }
            do {
                let url = try ReviewIconCatalog.resource(name, type: "png")
                guard let image = UIImage(contentsOfFile: url.path)
                else { throw CocoaError(.fileReadCorruptFile) }
                Self.images[name] = image
                return image
            } catch {
                iconLog.error("Missing icon preview \(name): \(error)")
                return nil
            }
        }

        func imageName(dark: Bool) -> String {
            dark ? previewImageName + "-Dark" : previewImageName
        }
    }

    let icons: [Icon]

    static let bundled = Result { () throws -> Self in
        do {
            let url = try resource("AppIcons", type: "json")
            let catalog = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
            guard !catalog.icons.isEmpty,
                  Set(catalog.icons.map(\.id)).count == catalog.icons.count,
                  Set(catalog.icons.map(\.assetName)).count == catalog.icons.count
            else { throw CocoaError(.fileReadCorruptFile) }
            return catalog
        } catch {
            iconLog
                .error(
                    "Could not load the icon catalog. \(error.localizedDescription, privacy: .private)",
                )
            throw error
        }
    }

    func alternateName(for icon: Icon) -> String? {
        icon.id == icons.first?.id ? nil : icon.assetName
    }

    func selectedIcon(named name: String?) -> Icon? {
        icons.first { alternateName(for: $0) == name }
    }

    /// Only use filenames from our bundle, even if the previously selected
    /// alternate has been removed since the last launch.
    public static func previewURL(forAlternateIconName name: String?, dark: Bool) throws -> URL {
        let catalog = try bundled.get()
        guard let icon = catalog.selectedIcon(named: name)
        else { throw CocoaError(.fileNoSuchFile) }
        return try resource(icon.imageName(dark: dark), type: "png")
    }

    private static func resource(_ name: String, type: String) throws -> URL {
        guard let url = Bundle.module.url(
            forResource: name,
            withExtension: type,
            subdirectory: "IconPreviews",
        ) else { throw CocoaError(.fileNoSuchFile) }
        return url
    }
}

@MainActor @Observable
final class ReviewIconSelection {
    enum Status {
        case ready
        case changing(ReviewIconCatalog.Icon.ID)
        case failed(any Error)
    }

    private let setting: any ReviewIconSetting
    private(set) var status = Status.ready
    private(set) var current: String?

    init(_ setting: any ReviewIconSetting) {
        self.setting = setting
        current = setting.alternateIconName
    }

    var supported: Bool {
        setting.supportsAlternateIcons
    }

    var dockOnly: Bool {
        setting.dockOnly
    }

    var changing: ReviewIconCatalog.Icon.ID? {
        if case let .changing(id) = status {
            return id
        }
        return nil
    }

    func refresh() {
        current = setting.alternateIconName
    }

    func select(_ icon: ReviewIconCatalog.Icon) async {
        guard supported, changing == nil, case let .success(catalog) = ReviewIconCatalog.bundled,
              catalog.icons.contains(icon) else { return }
        let name = catalog.alternateName(for: icon)
        refresh()
        guard current != name else { return }
        status = .changing(icon.id)
        do {
            try await setting.setAlternateIconName(name)
            status = .ready
        } catch {
            iconLog
                .error(
                    "Could not change the icon. \(error.localizedDescription, privacy: .private)",
                )
            status = .failed(error)
        }
        refresh()
    }
}
