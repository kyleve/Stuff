import Foundation
import MrReviewAPI
import Synchronization

/// PullRead includes the repository registration, PR, comparison and file.
/// Both interactive and speculative reads use a verified pin.
/// Never reuse a transient failure or hold the cache lock while Git runs.
final class PullPatchCache: Sendable {
    private struct Entry {
        let target: PullRead
        let context: Int
        let patch: PullPatch
        let bytes: Int
    }

    private let entries = Mutex<[Entry]>([])
    private let limit: Int
    private let byteLimit: Int

    init(limit: Int = 64, byteLimit: Int = 16 * 1024 * 1024) {
        self.limit = limit
        self.byteLimit = byteLimit
    }

    func read(
        _ target: PullRead,
        context: Int,
        load: () throws -> PullPatch,
    ) rethrows -> PullPatch {
        let hit = entries.withLock { entries -> PullPatch? in
            guard let index = entries.firstIndex(where: {
                $0.target == target && $0.context == context
            }) else { return nil }
            let entry = entries.remove(at: index)
            entries.append(entry)
            return entry.patch
        }
        if let hit {
            return hit
        }

        let patch = try load()
        guard patch.issue == nil, limit > 0,
              let bytes = try? JSONEncoder().encode(patch).count,
              bytes <= byteLimit else { return patch }
        entries.withLock { entries in
            // A foreground reader may have filled this entry while the
            // background worker was reading the same immutable patch.
            guard !entries.contains(where: { $0.target == target && $0.context == context })
            else { return }
            var total = entries.reduce(bytes) { $0 + $1.bytes }
            while entries.count >= limit || total > byteLimit {
                total -= entries.removeFirst().bytes
            }
            entries.append(Entry(target: target, context: context, patch: patch, bytes: bytes))
        }
        return patch
    }
}

extension PullFiles {
    func warmFirstPatch(_ prepared: PreparedPull, registration: UUID) throws {
        let pin = prepared.pin
        guard let file = pin.diff.files.first(where: {
            $0.textPatchIssue == nil && ($0.additions != 0 || $0.deletions != 0)
        }) else { return }
        let target = PullRead(
            id: pin.metadata.summary.id,
            registration: registration,
            comparison: prepared.comparison,
            fileID: file.id,
        )
        // Match the reader's initial context. Expanded patches have their own keys.
        _ = try patch(pin, target: target, context: 3)
    }

    func patch(_ pin: PinnedPull, target: PullRead, context: Int) throws -> PullPatch {
        try patches.read(target, context: context) {
            try git.patch(diff: pin.diff, fileID: target.fileID, context: context)
        }
    }
}
