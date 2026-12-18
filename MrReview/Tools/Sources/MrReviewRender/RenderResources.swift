import Foundation

/// Resolve both workers from the trusted executable, never the data checkout.
/// A bundled helper has its own Bundle.main rooted in Contents/Helpers.
package struct RenderResources: Sendable {
    package static let current = Self(executable: Bundle.main.executableURL)
    package let directory: URL
    package let modules: URL

    package init(executable: URL?) {
        if let helpers = executable?.resolvingSymlinksInPath().deletingLastPathComponent(),
           helpers.lastPathComponent == "Helpers",
           helpers.deletingLastPathComponent().lastPathComponent == "Contents"
        {
            // A missing bundled worker must fail here instead of quietly
            // running whatever is in the checkout used to build the app.
            directory = helpers.deletingLastPathComponent().appending(path: "Resources")
            modules = directory.appending(path: "node_modules")
        } else {
            directory = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            modules = directory.deletingLastPathComponent().deletingLastPathComponent()
                .appending(path: "node_modules")
        }
    }
}
