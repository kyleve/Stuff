import Foundation
import MrReviewRender
import Testing

@Test func developmentWorkerAndReadPermissionUseTheSameCheckout() {
    let worker = RenderResources(executable: nil)
    let workspace = worker.modules.deletingLastPathComponent()
    #expect(worker.modules.lastPathComponent == "node_modules")
    #expect(worker.directory.path == workspace.appending(path: "Apple/Apps/MrReview/Tools").path)
}

@Test func aMissingBundledWorkerNeverFallsBackToSource() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let contents = root.appending(path: "Mr Review Server.app/Contents")
    let helper = contents.appending(path: "Helpers/mr-review")
    let manager = FileManager.default
    try manager.createDirectory(
        at: helper.deletingLastPathComponent(),
        withIntermediateDirectories: true,
    )
    defer { try? manager.removeItem(at: root) }
    try Data().write(to: helper)
    let alias = root.appending(path: "mr-review")
    try manager.createSymbolicLink(at: alias, withDestinationURL: helper)
    let expected = contents.resolvingSymlinksInPath().appending(path: "Resources")
    for path in [helper, alias] {
        let resources = RenderResources(executable: path)
        #expect(resources.directory.path == expected.path)
        #expect(resources.modules.path == expected.appending(path: "node_modules").path)
    }
}
