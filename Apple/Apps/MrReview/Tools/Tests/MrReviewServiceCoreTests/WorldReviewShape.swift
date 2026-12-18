import Foundation
import MrReviewAPI
import Testing

/// A value-only description shared with reader tests. Every host materializes
/// its own commits, registrations, credentials and mutable delivery state.
struct WorldReviewShape: Decodable, Sendable {
    enum Name: String, CaseIterable, Decodable {
        case large
        case stack
        case busy
        case plan
    }

    struct Group: Decodable, Sendable {
        let count: Int
        let lines: Int
    }

    struct Thread: Decodable, Sendable {
        let outdated: Bool
        let messages: [String]
    }

    private struct Examples: Decodable {
        let version: Int
        let reviews: [WorldReviewShape]
    }

    let name: Name
    let title: String
    let groups: [Group]
    let stack: [Int]
    let threads: [Thread]
    let planComment: String?
    let codeDraft: String?

    static func load(_ name: Name) throws -> Self {
        let path = URL(filePath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "ReviewShapes.json")
        let examples = try JSONDecoder().decode(Examples.self, from: Data(contentsOf: path))
        try #require(examples.version == 1)
        try #require(examples.reviews.map(\.name) == Name.allCases)
        let review = try #require(examples.reviews.first { $0.name == name })
        try #require(!review.groups.isEmpty)
        try #require(review.groups.allSatisfy { $0.count > 0 && $0.lines > 0 })
        return review
    }

    var lines: [Int] {
        groups.flatMap { Array(repeating: $0.lines, count: $0.count) }
    }

    static func path(_ index: Int) -> String {
        String(format: "Sources/Item%04d.swift", index)
    }

    func materialize(in source: URL, pull: Int) throws {
        let folder = source.appending(path: "Sources")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard pull == Fixture.id.number else {
            try Data("let neighbor = \(pull)\n".utf8)
                .write(to: folder.appending(path: "Neighbor\(pull).swift"))
            return
        }
        var index = 0
        for group in groups {
            let text = (1 ... group.lines).map { "let value\($0) = \($0)" }.joined(separator: "\n")
            for _ in 0 ..< group.count {
                // Keep equal-sized files from sharing one blob in the object store.
                let bytes = Data((text + " // Item\(index)\n").utf8)
                try bytes.write(to: source.appending(path: Self.path(index)))
                index += 1
            }
        }
    }

    /// The same ordered membership drives the discovery outline and the
    /// independent full-stack read used when opening an individual PR.
    func response(
        number: Int?,
        revisions: [Int: WorldRepository.Revision],
    ) throws -> Data {
        let numbers = stack.isEmpty ? [Fixture.id.number] : stack
        let records = try numbers.map { try #require(revisions[$0]) }
        let entries = records.enumerated().map { offset, revision in
            let member = revision.pull(extra: "")
            return #"{"position":\#(offset + 1),"pullRequest":\#(member)}"#
        }
        let page = Fixture.page(entries.joined(separator: ","), more: false, total: entries.count)
        let chain = #"{"id":"chain","entries":\#(page)}"#
        let lifetime = #","timelineItems":{"nodes":[]}"#
        if let number {
            let revision = try #require(revisions[number])
            let fields = lifetime + (stack.isEmpty ? "" : ",\"stack\":" + chain)
            return Fixture.response(",\"pullRequest\":" + revision.pull(extra: fields))
        }
        let fields = lifetime + (stack.isEmpty ? "" : ",\"outline\":" + chain)
        let pulls = records.map { $0.pull(extra: fields) }.joined(separator: ",")
        let listing = Fixture.page(pulls, more: false, total: records.count)
        return Fixture.response(",\"pullRequests\":" + listing)
    }
}
