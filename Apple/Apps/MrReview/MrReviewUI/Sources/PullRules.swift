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

extension PullClassification {
    /// An ordinary classification changes only the header. Avoid rehosting
    /// every visible line when it matches the initial unfolded presentation.
    var rowRules: Self? {
        if level == .regular, file.presentation == .regular, !settings, warnings.isEmpty,
           ranges.allSatisfy({ $0.decision.presentation == .regular })
        {
            return nil
        }
        return self
    }
}

extension PullReader {
    var usingRules: Bool {
        rules != nil && rulesEnabled
    }

    func classification(_ file: String) -> PullClassification? {
        usingRules ? section(file)?.decision?.classification : nil
    }

    var visibleRuleFile: String? {
        guard let file = scroll?.position.file ?? topFile ?? target?.fileID,
              indices[file] != nil, rulesPending(file) else { return nil }
        return file
    }

    func rulesPending(_ file: String) -> Bool {
        usingRules && section(file)?.decision == nil && section(file)?.ruleFailure == nil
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
            section(file)?.decision = nil
            section(file)?.ruleFailure = explanation(error)
            fileTree.refresh(file, reader: self)
            rulesChanged(file)
        }
    }

    func install(_ result: PullRuleResult, file: String, preserveReading: Bool = true) {
        reads[file] = nil
        guard let section = section(file) else { return }
        let hadFailure = section.ruleFailure != nil
        let previous = section.decision
        guard hadFailure || result != previous else { return }
        if hadFailure {
            section.ruleFailure = nil
        }
        section.decision = result
        // The diff waits for each image's rules. A regular image becoming
        // readable doesn't change the tree. Failures can reveal archived files.
        if hadFailure || (previous?.classification.level ?? .regular) != result.classification
            .level
        {
            fileTree.refresh(file, reader: self)
        }
        guard hadFailure || section.file.isImage ||
            previous?.classification.rowRules != result.classification.rowRules else { return }
        rulesChanged(file, preserveReading: preserveReading)
    }

    func saveLevel(_ level: PullCriticality?, file: String, expected: UUID) async {
        guard let rules, usingRules, !saving.contains(file) else { return }
        guard section(file)?.decision?.version == expected else {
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
            install(result, file: file, preserveReading: false)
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
        let known = Set(sections.lazy.filter { $0.decision != nil || $0.ruleFailure != nil }
            .map(\.id))
            .union(reads.keys)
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
        for section in sections where section.decision != nil || section.ruleFailure != nil {
            section.decision = nil
            section.ruleFailure = nil
        }
        rebuildRules()
    }

    func toggleEverything() {
        if showEverything {
            showEverything = false
            rebuildRules()
            if let returnPosition {
                restore(returnPosition)
            }
            returnPosition = nil
        } else {
            returnPosition = top ?? .init(file: "")
            showEverything = true
            rebuildRules()
        }
    }
}
