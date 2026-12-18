import Foundation
import MrReviewAPI
@testable import MrReviewUI
import SnapshotKit
import SnapshotKitTesting
import SwiftUI
import Testing

/// This target only reads the portable fixture. No host, credential, Git
/// checkout or recording machinery is linked into the reader.
@MainActor
struct SharedReviewTests {
    private final class BundleToken {}

    private struct Catalog: Decodable {
        let version: Int
        let reviews: [Example]
    }

    private struct Example: Decodable {
        struct Group: Decodable {
            let count: Int
            let lines: Int
        }

        let name: String
        let title: String
        let stack: [Int]
        let groups: [Group]

        var lengths: [Int] {
            groups.flatMap { Array(repeating: $0.lines, count: $0.count) }
        }

        func makeReview() -> PullReview {
            let repository = "Example/Reader"
            func summary(_ number: Int) -> PullSummary {
                PullSummary(
                    id: .init(repository: repository, number: number),
                    title: number == 2 ? title : "PR \(number)",
                    baseRef: "branch-\(number - 1)",
                    headRef: "branch-\(number)",
                    base: "h\(number - 1)",
                    head: "h\(number)",
                    draft: number == 2,
                    state: "OPEN",
                )
            }
            let files = lengths.enumerated().map { index, lines in
                PullFile(
                    id: "file-\(index)",
                    status: "A",
                    old: nil,
                    new: .init(
                        path: String(format: "Sources/Item%04d.swift", index),
                        mode: "100644",
                        oid: "blob-\(index)",
                    ),
                    additions: lines,
                    deletions: 0,
                )
            }
            return PullReview(
                repository: .init(
                    id: "repo",
                    name: repository,
                    account: "owner",
                    registration: UUID(),
                ),
                metadata: .init(
                    summary: summary(2),
                    body: "Summary",
                    stack: stack.map(summary),
                    issue: nil,
                ),
                diff: .init(id: "pair", base: "h1", mergeBase: "h1", head: "h2", files: files),
                focus: [],
                plans: [],
            )
        }
    }

    private func examples() throws -> [Example] {
        let url = try #require(Bundle(for: BundleToken.self).url(
            forResource: "ReviewShapes",
            withExtension: "json",
        ))
        let data = try Data(contentsOf: url)
        let catalog = try JSONDecoder().decode(Catalog.self, from: data)
        try #require(catalog.version == 1)
        try #require(catalog.reviews.map(\.name) == ["large", "stack", "busy", "plan"])
        return catalog.reviews
    }

    @Test func patchesStayLocalToOneReader() async throws {
        for example in try examples() {
            let reader = PullReader(example.makeReview())
            let other = PullReader(example.makeReview())
            #expect(reader.review.repository.registration != other.review.repository.registration)
            let files = reader.review.diff.files
            #expect(files.compactMap(\.additions) == example.lengths)
            #expect(reader.review.metadata.stack.map(\.id.number) == example.stack)
            if example.name == "large" {
                #expect(files.count == 539)
                #expect(example.lengths.reduce(0, +) == 96288)
            }
            try #require(files.count >= 2)
            var reads = 0
            for index in [0, files.count - 1, 0] {
                let file = files[index]
                await reader.load(file.id) { _ in
                    reads += 1
                    let count = example.lengths[index]
                    let header = PullLine(
                        kind: .header,
                        old: nil,
                        new: nil,
                        text: "@@ -0,0 +1,\(count) @@",
                    )
                    let lines = (1 ... count).map { number in
                        let suffix = number == count ? " // Item\(index)" : ""
                        return PullLine(
                            kind: .addition,
                            old: nil,
                            new: number,
                            text: "let value\(number) = \(number)\(suffix)",
                        )
                    }
                    return PullPatch(file: file, lines: [header] + lines, issue: nil)
                }
                let patch = try #require(reader.section(file.id)?.patch)
                #expect(patch.lines.compactMap(\.new).count == example.lengths[index])
                #expect(patch.lines.first(where: { $0.new == 1 })?.text == "let value1 = 1")
                #expect(patch.lines.last?.text.hasSuffix(" // Item\(index)") == true)
                #expect(other.section(file.id)?.patch == nil)
            }
            #expect(reads == 2)
        }
    }

    @Test func stackFiles() async throws {
        let example = try #require(try examples().first { $0.name == "stack" })
        let reader = PullReader(example.makeReview())
        try #require(reader.review.metadata.stack.map(\.id.number) == [1, 2, 3])
        try #require(reader.review.diff.files.count == 6)
        let files = PullFileList(reader: reader, query: "", select: { $0() })
        await assertSnapshots(
            of: files.reviewRoot(),
            named: "MiddlePR",
            configurations: SnapshotConfiguration.combinations(devices: [.iPhoneFullContent]),
            settle: .settledAtLeast(minDuration: 0.6),
        )
    }
}
