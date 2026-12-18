import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

extension WorldChecks {
    func comparison() async throws {
        let sources = try await pull(.sources, as: [PullRepository].self)
        #expect(sources.map(\.name) == [Fixture.repository])
        let listings = try await pull(.listings, as: [PullListing].self)
        #expect(listings.first?.pulls.map(\.id) == [Fixture.id])
        let initial = try await pull(.open(Fixture.id), as: PullReviewStart.self)
        #expect(initial.head == listings.first?.pulls.first?.head)
        let head = try world.repository.commitMedia(modelValue: 1)
        let current = try await pull(.openCurrent(Fixture.id), as: PullReviewStart.self)
        try #require(current.head == head)
        let registration = current.repository.registration
        let pin = PullDestination(
            id: Fixture.id,
            registration: registration,
            comparison: current.page.request.comparison,
            fileID: nil,
            side: nil,
            lines: nil,
        )
        let pinned = try await pull(.pinned(pin), as: PullReviewStart.self)
        #expect(pinned.head == head && pinned.head != initial.head)
        let open = InboxOpen(pull: Fixture.id, registration: registration)
        let home = try await pull(.inbox(.opened(open)), as: InboxPage.self)
        let known = try #require(await world.mini.state.inbox?.knownReviews?[registration])
        #expect(known.numbers.contains(Fixture.id.number))
        #expect(home.rows.allSatisfy { $0.newReviewCreatedAt == nil })
        _ = try await world.mini.perform(.catalog(.plan(
            .register,
            Fixture.repository,
            Fixture.series,
            nil,
        )))
        let binding = try #require(await world.mini.state.pulls?.bindingIDs[Fixture.series])
        let association = PullAssociation(
            id: Fixture.id,
            registration: registration,
            comparison: pin.comparison,
            binding: binding,
            series: Fixture.series,
            checksum: nil,
            revision: nil,
        )
        let verified = try await pull(.validate(association, reviewID: world.planID), as: Bool.self)
        #expect(verified)
        let next = PullPageRequest(
            id: Fixture.id,
            registration: registration,
            comparison: pin.comparison,
            offset: 1,
        )
        let page = try await pull(.files(next), as: PullFilePage.self)
        #expect(page.request == next)
        #expect(page.files == Array(current.page.files.dropFirst()))
        func target(_ path: String) throws -> PullRead {
            let file = try #require(current.page.files.first { $0.path == path })
            return PullRead(
                id: Fixture.id,
                registration: registration,
                comparison: pin.comparison,
                fileID: file.id,
            )
        }
        let text = try target("Example.md")
        let picture = try target("picture.png")
        let patch = try await pull(.patch(text, context: 3), as: PullPatch.self)
        #expect(patch.lines.contains { $0.text == "# Reader" && $0.new == 1 })
        let document = try await pull(.document(text, side: .new), as: PullMarkdown.self)
        let asset = try #require(document.assets.first { $0.value == "picture.png" }?.key)
        let embedded = try await send(.documentAsset) {
            try await $0.pull(.documentAsset(text, side: .new, assetID: asset))
        }
        let image = try await send(.image) { try await $0.pull(.image(picture, side: .new)) }
        #expect(image == embedded && image.starts(with: [137, 80, 78, 71]))
        let syntax = try await pull(.syntax(.patch(text, context: 3)), as: SyntaxPatch.self)
        #expect(!syntax.new.isEmpty)
        #expect(syntax.new.allSatisfy { $0.line <= 3 })
        let snippet = try await pull(
            .syntax(.snippet(language: "swift", source: "let x = 1")),
            as: [SyntaxRun].self,
        )
        #expect(snippet.contains { $0.kind == .keyword })
        try await code(text, pin: pin, head: head)
        try await rules(text, pin: pin, head: head)
    }

    private func rules(_ text: PullRead, pin: PullDestination, head: String) async throws {
        let original = try await pull(.ruleVersion, as: UUID.self)
        let current = try await pull(.rules(text, preview: false), as: PullRuleResult.self)
        let proposed = try await pull(.rules(text, preview: true), as: PullRuleResult.self)
        #expect(current.override == nil && proposed.override == nil)
        let settings = try await pull(.preview(pin), as: PullRulePreview.self)
        #expect(settings.fileCount == 3)
        let override = try await pull(
            .override(text, level: .critical, version: current.version),
            as: PullRuleResult.self,
        )
        #expect(override.override == .critical)
        let changed = try await pull(.ruleVersion, as: UUID.self)
        #expect(original != changed)
        let clear = try await pull(
            .override(text, level: nil, version: override.version),
            as: PullRuleResult.self,
        )
        #expect(clear.override == nil)
        let enabled = try await pull(.setProtocolViewer(pin, enabled: true), as: Bool.self)
        #expect(enabled)
        for preview in [false, true] {
            let index = try await pull(.viewers(pin, preview: preview), as: PullViewerIndex.self)
            #expect(index.protocolOverride)
            let target = try #require(index.targets.first { $0.kind == .file })
            let view = try await pull(
                .viewer(pin, targetID: target.id, preview: preview),
                as: PullViewerManifest.self,
            )
            #expect(view.comparison == pin.comparison && view.new?.revision == head)
            #expect(view.target == target)
        }

        let progress = try await pull(.progress(.read(.pull(pin))), as: ProgressSnapshot.self)
        let model = try #require(progress.files.first { $0.path.hasSuffix("Example.tla") })
        #expect(model.state == .remaining)
        let mark = ProgressWrite(target: model.target, action: .review)
        let mac = try #require(world.mac.session.grant?.transport)
        let receipt = try await JSONDecoder().decode(
            ProgressReceipt.self,
            from: mac.pull(.progress(.write(mark))),
        )
        #expect(receipt.applied && receipt.id == mark.id)

        let next = try world.repository.commitMedia(modelValue: 2)
        let latest = try await pull(.openCurrent(Fixture.id), as: PullReviewStart.self)
        #expect(latest.head == next)
        let revision = PullDestination(
            id: pin.id,
            registration: pin.registration,
            comparison: latest.page.request.comparison,
            fileID: nil,
            side: nil,
            lines: nil,
        )
        let updated = try await pull(.progress(.read(.pull(revision))), as: ProgressSnapshot.self)
        let file = try #require(updated.files.first { $0.path == model.path })
        #expect(file.canCompare)
        let latestIndex = try await pull(
            .viewers(revision, preview: false),
            as: PullViewerIndex.self,
        )
        #expect(latestIndex.protocolOverride)
        #expect(latestIndex.targets.contains { $0.fileIDs.contains(file.target.fileID) })
        let options = try await pull(
            .progress(.viewerOptions(file.target)),
            as: ProgressViewerOptions.self,
        )
        let choice = try #require(options.choices.first { $0.target.kind == .file })
        #expect(choice.baseline == pin.comparison)
        let view = try await pull(
            .progress(.viewer(file.target, choiceID: choice.id, side: .new)),
            as: PullViewerManifest.self,
        )
        #expect(view.old?.revision == head && view.new?.revision == next)
        #expect(view.old?.nodes.contains { $0.detail.contains("Init == 1") } == true)
        #expect(view.new?.nodes.contains { $0.detail.contains("Init == 2") } == true)
        let disabled = try await pull(.setProtocolViewer(revision, enabled: false), as: Bool.self)
        #expect(disabled)
        let hidden = try await pull(.viewers(revision, preview: false), as: PullViewerIndex.self)
        #expect(hidden.targets.isEmpty)
    }

    private func code(_ target: PullRead, pin: PullDestination, head: String) async throws {
        let initial = try await pull(.code(pin, .read), as: CodeWorkspace.self)
        let feedback = try #require(initial.feedback)
        #expect(feedback.scope.head == head)
        let anchor = CodeAnchor(
            target: target,
            commit: head,
            path: "Example.md",
            side: .new,
            lines: 1 ... 1,
            quote: "# Reader",
        )
        for thread in [nil, "unavailable"] {
            let draft = CodeDraft(
                id: UUID(),
                version: UUID(),
                parent: nil,
                anchor: anchor,
                threadID: thread,
                body: "Private",
                includesAgentText: false,
            )
            let saved = try await pull(.code(pin, .save(draft)), as: CodeWorkspace.self)
            #expect(saved.drafts == [draft])
            let discarded = try await pull(
                .code(pin, .discard(draft.version)),
                as: CodeWorkspace.self,
            )
            #expect(discarded.drafts.isEmpty)
        }
        let question = try CodeQuestion(
            id: UUID(),
            anchor: anchor,
            origin: #require(initial.origins.first),
            previous: nil,
            text: "Explain this",
        )
        let queued = try await pull(.code(pin, .ask(question)), as: CodeWorkspace.self)
        #expect(queued.questions.first?.question == question)
        let tasks = await world.mini.codeTasks
        await tasks[question.id]?.task.value
        let mac = try #require(world.mac.session.grant?.transport)
        let answered = try await JSONDecoder().decode(
            CodeWorkspace.self,
            from: mac.pull(.code(pin, .read)),
        )
        #expect(answered.questions.first?.answer == "Private explanation")
        let id = UUID()
        try await reject(.code(pin, .preview([id])), 409)
        let unconfirmed = CodePreview(
            scope: feedback.scope,
            comparison: pin.comparison,
            mergeBase: head,
            drafts: [],
            replies: [],
        )
        try await reject(.code(pin, .submit(id, unconfirmed)), 409)
        try await reject(.code(pin, .reconcile(id)), 404)
        try await reject(.code(pin, .confirmDiscard(id)), 404)
        for resolve in [true, false] {
            let thread = CodeThread(
                id: "unavailable",
                path: anchor.path,
                side: .new,
                startSide: nil,
                lines: anchor.lines,
                originalLines: nil,
                originalCommit: head,
                quote: anchor.quote,
                resolved: !resolve,
                outdated: false,
                canReply: true,
                canResolve: resolve,
                canReopen: !resolve,
                messages: [],
            )
            try await reject(.code(pin, .thread(id, thread, resolve: resolve)), 409)
        }
        let final = try await pull(.code(pin, .read), as: CodeWorkspace.self)
        #expect(final.drafts.isEmpty && final.questions == answered.questions)
        #expect(final.submissions.isEmpty && final.actions.isEmpty)
        #expect(world.repository.github.attempts == 0)
    }
}
