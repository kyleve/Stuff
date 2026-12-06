import Foundation
import MrReviewDocuments

do {
    guard CommandLine.arguments.count == 3, CommandLine.arguments[1] == "check-all" else {
        throw DocumentError.invalid("Usage: mr-review-check check-all CHECKOUT")
    }
    let root = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
    let count = try PlanLibrary.checkAll(root: root)
    print("Verified \(count) named \(count == 1 ? "revision" : "revisions").")
} catch {
    FileHandle.standardError.write(Data("mr-review-check: \(error.localizedDescription)\n".utf8))
    exit(1)
}
