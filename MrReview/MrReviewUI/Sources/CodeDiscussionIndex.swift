import Foundation
import MrReviewAPI

/// GitHub returns the same inline comment in both a thread and its submitting review.
/// Keep review membership intact for publishing and group only the reader's copy.
struct CodeDiscussionIndex {
    private(set) var open: [Row]
    private(set) var resolved: [Row]
    private var events: [Entry]
    var activity: [CodeMessage] {
        events.map(\.message)
    }

    init(_ feedback: CodeFeedback) {
        let links = ReviewMarkdown.Links.pull(feedback.scope.id, revision: feedback.scope.head)
        let rows = feedback.threads.map { Row($0, links: links) }
            .sorted { $0.updated > $1.updated }
        open = rows.filter { !$0.thread.resolved }
        resolved = rows.filter(\.thread.resolved)

        // Account for every reply before searching or collapsing resolved threads. A
        // review can also carry a comment for which GitHub supplied no thread.
        var seen = Set(feedback.threads.flatMap { $0.messages.map(\.id) })
        var messages = feedback.conversation
        for review in feedback.reviews {
            let summary = review.summary
            if summary.state != "COMMENTED" ||
                !summary.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            {
                messages.append(summary)
            }
            messages.append(contentsOf: review.messages)
        }
        events = messages.filter { seen.insert($0.id).inserted }
            .map { Entry($0, links: links) }
            .sorted { $0.updated > $1.updated }
    }

    var threadOrder: [CodeThread] {
        open.map(\.thread) + resolved.map(\.thread)
    }

    func filtered(by query: String) -> Self {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return self }
        var result = self
        result.open = open.filter { $0.search.localizedCaseInsensitiveContains(term) }
        result.resolved = resolved.filter { $0.search.localizedCaseInsensitiveContains(term) }
        result.events = events.filter { $0.search.localizedCaseInsensitiveContains(term) }
        return result
    }

    struct Row: Identifiable {
        let thread: CodeThread
        let title: String
        let excerpt: String
        let latest: CodeMessage?
        let imageCount: Int
        fileprivate let updated: Date
        fileprivate let search: String
        var id: CodeThread.ID {
            thread.id
        }

        fileprivate init(_ thread: CodeThread, links: ReviewMarkdown.Links) {
            self.thread = thread
            let entries = thread.messages.map { Entry($0, links: links) }
            // A reply can arrive in the same second as the opening comment.
            let newest = entries.reversed().max { $0.updated < $1.updated }
            latest = newest?.message
            updated = newest?.updated ?? .distantPast
            imageCount = entries.reduce(0) { $0 + $1.imageCount }
            search = ([thread.path] + entries.map(\.search)).joined(separator: "\n")

            let heading = entries.first?.text.prefixMatch(
                of: /^\*\*([^*\r\n]+)\*\*(?:\h*·\h*|\h*(?:\R|$))/,
            )
            title = heading.map { String($0.1) }
                ?? String(thread.path.split(separator: "/").last ?? "")
            var preview = newest?.text ?? ""
            if let heading, newest?.message.id == entries.first?.message.id {
                preview.removeSubrange(heading.range)
                // Screenshot notes put the simulator and build before the actual change.
                let fixture = /^(?:[\w ]+ )?[Ss]imulator (?:fixtures?|examples?|samples?) at [0-9a-f]{7,40}\.\s+/
                preview = preview.replacing(fixture, with: "")
            }
            let attribution = "> _Posted by an AI agent on the repository owner's behalf._"
            if preview.hasSuffix(attribution) {
                preview.removeLast(attribution.count)
            }
            excerpt = preview.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private struct Entry {
        let message: CodeMessage
        let text: String
        let imageCount: Int
        let updated: Date
        let search: String

        init(_ message: CodeMessage, links: ReviewMarkdown.Links) {
            self.message = message
            let markup = GitHubMarkup(message.body, links: links)
            text = markup.text.trimmingCharacters(in: .whitespacesAndNewlines)
            imageCount = markup.images.count
            updated = (try? Date(message.updated, strategy: .iso8601)) ?? .distantPast
            let fields = [message.author, message.state, text].compactMap(\.self)
            search = (fields + markup.images.map(\.label)).joined(separator: "\n")
        }
    }
}
