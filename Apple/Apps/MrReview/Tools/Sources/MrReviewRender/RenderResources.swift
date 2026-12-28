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
            // Preserve the worker's path spelling. Standardizing /private/tmp to /tmp
            // makes Node reject the workspace modules under its read permission.
            let apps = directory.deletingLastPathComponent().deletingLastPathComponent()
            let workspace = apps.deletingLastPathComponent().deletingLastPathComponent()
            modules = workspace.appending(path: "node_modules")
        }
    }
}
