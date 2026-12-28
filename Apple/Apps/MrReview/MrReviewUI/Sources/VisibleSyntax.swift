import Foundation
import MrReviewAPI

/// Each reader owns one request per visible file. A failed optional read
/// must not be retried on every layout pass. Leaving and returning retries it.
@MainActor
final class VisibleSyntax {
    private struct Load {
        let context: Int
        let generation: UUID
        let task: Task<Void, Never>
    }

    private var active = [Int: Load]()

    func cancel() {
        for load in active.values {
            load.task.cancel()
        }
        active.removeAll()
    }

    func update(_ visible: IndexSet, reader: PullReader, syntax: ReviewSyntax?) {
        guard let syntax else {
            if !active.isEmpty {
                cancel()
            }
            return
        }
        for (index, load) in active where !visible.contains(index) ||
            reader.sections[index].context != load.context || load.generation != syntax.generation
        {
            load.task.cancel()
            active[index] = nil
        }
        for index in visible where active[index] == nil {
            let section = reader.sections[index]
            guard section.syntax == nil, section.request == nil, section.patch != nil,
                  section.file.supportsSyntax else { continue }
            let context = section.context
            let target = PullRead(
                id: reader.review.metadata.summary.id,
                registration: reader.review.repository.registration,
                comparison: reader.review.diff.id,
                fileID: section.id,
            )
            let task = Task(priority: .utility) { [weak section] in
                guard !Task.isCancelled, let lines = await syntax.lines(target, context: context),
                      !Task.isCancelled, let section, section.context == context else { return }
                section.syntax = lines
            }
            active[index] = Load(context: context, generation: syntax.generation, task: task)
        }
    }
}
