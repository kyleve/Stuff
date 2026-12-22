import Foundation
import MrReviewAPI
import Testing

@Test func readLinksRoundTripAndNeverRouteCommands() throws {
    let id = PullID(repository: "owner/Repo", number: 17)
    let pin = PullDestination(
        id: id,
        registration: UUID(),
        comparison: "version",
        fileID: "file",
        side: .new,
        lines: 1 ... 2,
    )
    let file = PullRead(
        id: id,
        registration: pin.registration,
        comparison: pin.comparison,
        fileID: "file",
    )
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    for operation: PullQuery in [
        .sources,
        .viewers(pin, preview: false),
        .viewer(pin, targetID: "a123", preview: true),
        .listings,
        .open(id),
        .openCurrent(id),
        .pinned(pin),
        .ruleVersion,
        .progress(.version),
        .progress(.read(.pull(pin))),
        .code(
            pin,
            .read,
        ),
        .inbox(.read(after: "a+b&c=%")),
        .rules(file, preview: true),
        .patch(
            file,
            context: 3,
        ),
        .image(file, side: .old),
        .document(file, side: .old),
        .documentAsset(file, side: .new, assetID: String(repeating: "a", count: 64)),
        .files(.init(
            id: id,
            registration: pin.registration,
            comparison: pin.comparison,
            offset: 10,
        )),
    ] {
        let read = try #require(ReadResource(operation))
        var url = URLComponents()
        url.queryItems = read.query
        let query = try #require(URLComponents(string: url.string ?? "")).queryItems ?? []
        let parsed = try #require(ReadResource.parse(path: read.path, query: query))
        #expect(try encoder.encode(parsed) == encoder.encode(operation))
        #expect(ReadResource.parse(
            path: read.path,
            query: query + [.init(name: "unexpected", value: "1")],
        ) == nil)
    }
    #expect(ReadResource(.setProtocolViewer(pin, enabled: true)) == nil)
    #expect(ReadResource(.override(file, level: nil, version: UUID())) == nil)
    #expect(ReadResource.parse(
        path: ["inbox"],
        query: Array(repeating: .init(name: "after", value: "1"), count: 2),
    ) == nil)
}

@Test func discussionOrderUsesTheEntireLaunchAndSequence() {
    let latest = DiscussionOrder(launch: 2, sequence: 1)
    #expect(DiscussionOrder(headerValue: latest.headerValue) == latest)
    #expect(DiscussionOrder(launch: 1, sequence: .max) < latest)
    for value in ["", "1.", ".1", "2..1", "-1.2", "1.2.3"] {
        #expect(DiscussionOrder(headerValue: value) == nil)
    }
}
