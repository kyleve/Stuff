import Foundation
import MrReviewServiceStorage
import SwiftData

extension Installation {
    /// The old CLI can inspect one retired PR only if the owner already knows
    /// its number. Check every journal before abandoning the old installation.
    func auditPreviousRelease() throws -> Data {
        let file = generation.appending(path: "reviews.store")
        guard FileManager.default.fileExists(atPath: file.path),
              let lock = try lock()
        else {
            throw HostProblem(
                "Use a verified copy of the stopped 0011 home and the original checkout.",
            )
        }
        defer { withExtendedLifetime(lock) {} }
        try Self.secureDirectory(generation)
        guard try String(contentsOf: generation.appending(path: "build"), encoding: .utf8) ==
            "mr-review-0011"
        else {
            throw HostProblem("This check only reads a 0011 backup.")
        }
        let checkout = try checkoutIdentity(Identity(directory: generation))
        let schema = Schema(ServiceStorage.modelTypes)
        let config = ModelConfiguration(
            schema: schema,
            url: file,
            allowsSave: false,
            cloudKitDatabase: .none,
        )
        let container = try ModelContainer(for: schema, configurations: [config])
        let rows = try ModelContext(container).fetch(FetchDescriptor<ServiceCheckpoint>())
        guard rows.count == 1, let row = rows.first else { throw Access.unavailable }
        let previous = try JSONDecoder().decode(PreviousRelease.self, from: row.state)
        guard previous.checkout == checkout else {
            throw HostProblem(
                "The backup belongs to another registration. Stop and verify the original checkout.",
            )
        }
        return try Data(previous.report().utf8)
    }
}

/// Decode only the fields needed for the one-time audit. Never import a grant
/// or open an old store as the new registration.
struct PreviousRelease: Decodable {
    let checkout: String
    let drafts: [String: PrivateDrafts]
    let code: [String: CodeJournal]?

    func report() throws -> String {
        let journals = (code ?? [:]).values
        var unresolved = [String]()
        for journal in journals {
            for item in journal.submissions where item.holdsDrafts || item.outstanding != nil {
                unresolved.append("\(item.preview.scope.id.url) submission \(item.id)")
            }
            for action in journal.actions
                where action.stage == .uncertain || action.stage == .ready
            {
                unresolved.append("\(action.scope.id.url) thread action \(action.id)")
            }
        }
        guard unresolved.isEmpty else {
            throw HostProblem(
                "Keep 0011. Reconcile these operations with the original tools and repeat the audit on a fresh backup.\n" +
                    unresolved.sorted().joined(separator: "\n"),
            )
        }
        let planCount = drafts.values.reduce(0) { $0 + $1.drafts.count }
        let codeCount = journals.reduce(0) { $0 + $1.drafts.count }
        let questions = journals.reduce(0) { $0 + $1.questions.count }
        return """
        No unresolved GitHub actions in this 0011 backup.
        Preserve \(planCount) plan drafts, \(codeCount) code drafts and \(questions) private code exchanges.
        Check every device for unsent work and preserve earlier clearance evidence before switching.
        """
    }
}
