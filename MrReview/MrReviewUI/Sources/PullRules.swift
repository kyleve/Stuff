import Foundation
import MrReviewAPI
import MrReviewCore

@MainActor
struct PullRuleService {
    let read: (String) async throws -> PullRuleResult
    let write: (String, PullCriticality?, UUID) async throws -> PullRuleResult
    let preview: () async throws -> PullRulePreview

    static func live(_ session: ReviewSession, review: PullReview) -> Self {
        Self(
            read: { try await session.pullRules(review, fileID: $0) },
            write: { try await session.setPullOverride(review, fileID: $0, level: $1, version: $2)
            },
            preview: { try await session.previewPullRules(review) },
        )
    }
}

extension PullReader {
    var usingRules: Bool {
        rules != nil && rulesEnabled
    }

    func classification(_ file: String) -> PullClassification? {
        usingRules ? decisions[file]?.classification : nil
    }

    var visibleRuleFile: String? {
        guard let file = top.flatMap({ indices[$0.file] == nil ? nil : $0.file }) ?? target?.fileID,
              rulesPending(file) else { return nil }
        return file
    }

    func rulesPending(_ file: String) -> Bool {
        usingRules && decisions[file] == nil && ruleFailures[file] == nil
    }

    func readRules(_ file: String, force: Bool = false) async {
        guard let rules, usingRules, force || rulesPending(file) else { return }
        let token = force ? UUID() : reads[file] ?? UUID()
        reads[file] = token
        do {
            let result = try await rules.read(file)
            guard !Task.isCancelled, reads[file] == token else { return }
            install(result, file: file)
        } catch {
            guard !Task.isCancelled, reads[file] == token else { return }
            decisions[file] = nil
            ruleFailures[file] = explanation(error)
            rulesChanged(file)
        }
    }

    func install(_ result: PullRuleResult, file: String) {
        reads[file] = nil
        ruleFailures[file] = nil
        guard result != decisions[file] else { return }
        decisions[file] = result
        rulesChanged(file)
    }

    func saveLevel(_ level: PullCriticality?, file: String, expected: UUID) async {
        guard let rules, usingRules, !saving.contains(file) else { return }
        guard decisions[file]?.version == expected else {
            overrideFailure = "The rule changed. Inspect it again before choosing a level."
            return
        }
        let token = UUID()
        reads[file] = token
        saving.insert(file)
        defer { saving.remove(file) }
        do {
            let result = try await rules.write(file, level, expected)
            guard reads[file] == token, usingRules else { return }
            install(result, file: file)
        } catch {
            overrideFailure =
                "Couldn’t confirm the override. Check the current choice before retrying. " +
                explanation(error)
            await readRules(file, force: true)
        }
    }

    /// A remote reset can arrive while an earlier read is still in flight.
    /// Recheck only files the reader has already requested.
    func invalidateRules() async {
        let known = Set(decisions.keys).union(ruleFailures.keys).union(reads.keys)
        // Replace all tokens before awaiting the first file. A second
        // invalidation must still see every pending file, even those whose
        // original request has no cached classification yet.
        let generation = UUID()
        for file in known {
            reads[file] = generation
        }
        for file in known {
            guard !Task.isCancelled, usingRules else { return }
            guard reads[file] == generation else { continue }
            await readRules(file, force: true)
        }
    }

    func toggleRules() {
        rulesEnabled.toggle()
        reads.removeAll()
        decisions.removeAll()
        ruleFailures.removeAll()
        rebuildRules()
    }

    func toggleEverything() {
        if showEverything {
            showEverything = false
            rebuildRules()
            if let returnPosition {
                scroll = Scroll(position: returnPosition)
            }
            returnPosition = nil
        } else {
            returnPosition = top ?? .init(file: "")
            showEverything = true
            rebuildRules()
        }
    }
}
