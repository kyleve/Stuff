import Foundation
import MrReviewAPI
import MrReviewDocuments

/// The UUID is a local selection, independent of a branch name or directory.
/// Retiring and adding the same folder again deliberately creates new links.
struct RegisteredWorktree: Codable, Equatable {
    let id: UUID
    let label: String
    let path: String
    let identity: String
}

struct PlanCheckout {
    let selection: RegisteredWorktree?
    let installation: Installation
    let documents: PlanLibrary

    /// A series is one directory component. Keeping bare primary keys preserves
    /// existing links, agent bindings and PR registrations without migration.
    func key(_ series: String) -> String {
        (selection.map { $0.id.uuidString + "/" } ?? "") + series
    }

    func title(_ value: String) -> String {
        selection.map { "\($0.label) · \(value)" } ?? value
    }
}

extension Library {
    var primary: PlanCheckout {
        PlanCheckout(selection: nil, installation: installation, documents: documents)
    }

    func checkout(_ selection: RegisteredWorktree) throws -> PlanCheckout {
        let local = Installation(
            checkout: URL(filePath: selection.path),
            parent: installation.home.deletingLastPathComponent(),
        )
        guard local.checkout.path == selection.path,
              let verified = try? PlanLibrary(root: local.checkout),
              verified.checkoutIdentity == selection.identity else { throw Access.missing }
        // Keep parsed content between scans. PlanLibrary also checks the
        // pinned checkout and series while reading and installing writes.
        let library = worktreeDocuments[selection.id] ?? verified
        worktreeDocuments[selection.id] = library
        return PlanCheckout(selection: selection, installation: local, documents: library)
    }

    func checkout(id: UUID?) throws -> PlanCheckout {
        guard let id else { return primary }
        guard let selection = state.worktrees?.first(where: { $0.id == id })
        else { throw Access.missing }
        return try checkout(selection)
    }

    func plan(_ key: String) throws -> (source: PlanCheckout, series: String) {
        let parts = key.components(separatedBy: "/")
        guard parts.count > 1 else { return (primary, key) }
        guard parts.count == 2,
              let selection = state.worktrees?.first(where: { $0.id.uuidString == parts[0] }),
              worktreeIssues[selection.id] == nil else { throw Access.missing }
        return try (checkout(selection), parts[1])
    }

    /// A failed secondary checkout must neither expose stale activity nor
    /// interrupt access to unrelated plans. Keep its old IDs privately so
    /// restoring the exact pinned checkout can recover links and drafts.
    func scanWorktrees(_ next: inout LibraryState) throws -> ([ReviewSummary], [UUID: String]) {
        var inventory = try scan(primary, registrations: &next.registrations)
        var issues = [UUID: String]()
        for selection in next.worktrees ?? [] {
            var registrations = [String: Registration]()
            do {
                let source = try checkout(selection)
                let reviews = try scan(source, registrations: &registrations)
                inventory += reviews
            } catch {
                registrations = state.registrations
                    .filter { $0.key.hasPrefix(selection.id.uuidString + "/") }
                issues[selection.id] = "\(selection.label) is unavailable. Check the registered worktree and branch on the mini."
            }
            next.registrations.merge(registrations) { old, _ in old }
        }
        return (inventory, issues)
    }
}
