import Foundation
import MrReviewDocuments

do {
    let arguments = CommandLine.arguments
    if arguments.count == 3, arguments[1] == "check-all" {
        let root = URL(fileURLWithPath: arguments[2], isDirectory: true)
        let count = try PlanLibrary.checkAll(root: root)
        print("Verified \(count) named \(count == 1 ? "revision" : "revisions").")
    } else if arguments.count == 5, arguments[1] == "check-claim" {
        let root = URL(fileURLWithPath: arguments[2], isDirectory: true)
        try PlanLibrary.checkClaim(root: root, series: arguments[3], id: arguments[4])
        print("Verified the new claim against the exported tree.")
    } else {
        throw DocumentError
            .invalid("Usage: mr-review-check check-all CHECKOUT or check-claim CHECKOUT SERIES ID")
    }
} catch {
    FileHandle.standardError.write(Data("mr-review-check: \(error.localizedDescription)\n".utf8))
    exit(1)
}
