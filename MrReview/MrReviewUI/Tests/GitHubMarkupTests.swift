import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

struct GitHubMarkupTests {
    private let links = ReviewMarkdown.Links.pull(
        PullID(repository: "sample/Books", number: 24),
        revision: "abc123",
    )

    @Test func linkedScreenshotsKeepTheirMediaURLsAndViewerLinksInOrder() {
        let media = "https://media.githubusercontent.com/media/sample/Books/abc123"
        let file = "https://github.com/sample/Books/blob/abc123"
        let comment = GitHubMarkup("""
        **Pairing screen** · Simulator fixtures.

        [<img width="260" alt="Phone" src="\(media)/phone.png">](\(file)/phone.png) \
        [<img width="645" alt="Wide" src="\(media)/wide.png">](\(file)/wide.png)\
        [<img width="260" alt="Dark" src="\(media)/dark.png">](\(media)/dark.png)

        > _Posted by an AI agent on the repository owner's behalf._
        """, links: links)

        #expect(comment.images.map(\.label) == ["Phone", "Wide", "Dark"])
        #expect(comment.images.compactMap { $0.source?.absoluteString } == [
            "\(media)/phone.png",
            "\(media)/wide.png",
            "\(media)/dark.png",
        ])
        #expect(comment.images.compactMap { $0.link?.absoluteString } == [
            "\(file)/phone.png",
            "\(file)/wide.png",
            "\(media)/dark.png",
        ])
        let text = ReviewMarkdown(comment.text, links: links).linearText()
        #expect(String(text.characters) == """
        Pairing screen · Simulator fixtures.
        Posted by an AI agent on the repository owner's behalf.
        """)
        #expect(text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
    }

    @Test func htmlAndMarkdownImagesShareThePinnedRevisionAndKeepPlainLabels() {
        let comment = GitHubMarkup("""
        <a href="Docs/Guide.md#setup">
        <IMG title="Move > right" ALT='A &amp; B' data-src='ignored.png'
             SRC = 'figures/setup.png?v=1&amp;scale=2' />
        </a>
        [![Dark](figures/dark.png "Dark mode")](#discussion)
        <img src=figures/large.png>
        """, links: links)
        #expect(comment.text.isEmpty)
        #expect(comment.images.map(\.label) == ["A & B", "Dark", "Image"])
        let root = "https://github.com/sample/Books/blob/abc123"
        #expect(comment.images.compactMap { $0.source?.absoluteString } == [
            "\(root)/figures/setup.png?v=1&scale=2",
            "\(root)/figures/dark.png",
            "\(root)/figures/large.png",
        ])
        #expect(comment.images.compactMap { $0.link?.absoluteString } == [
            "\(root)/Docs/Guide.md#setup",
            "https://github.com/sample/Books/pull/24#discussion",
        ])
    }

    @Test func proseKeepsFormattingLinksAndReadablySpacedSentences() {
        let comment = GitHubMarkup("""
        <details open><summary>Results</summary>
        <p>Check <a href='Docs/Guide.md'>the guide</a><br />
        and <em>retry</em> ![Phone](shot.png), then <code>save()</code>.</p>
        </details>
        """, links: links)
        #expect(comment.images.map(\.label) == ["Phone"])
        #expect(comment.text.contains("  \n"))
        #expect(comment.text.contains("*retry*, then `save()`."))
        let text = ReviewMarkdown(comment.text, links: links).linearText()
        #expect(String(text.characters).hasPrefix("Results\nCheck the guide"))
        #expect(text.runs.compactMap { $0.link?.absoluteString } == [
            "https://github.com/sample/Books/blob/abc123/Docs/Guide.md",
        ])
        #expect(text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        #expect(text.runs.contains { $0.inlinePresentationIntent == .code })
    }

    @Test func escapedCodeStaysLiteral() {
        let comment = GitHubMarkup("<code>a &lt; b &amp;&amp; ok</code>", links: links)
        #expect(comment.text == "`a < b && ok`")
    }

    @Test func examplesAndCommentsNeverBecomeGalleryImages() {
        let examples = #"""
        `<img src="inside.png">` and ``![example](inside.png)``
        \<img src="literal.png"> and \![escaped](inside.png)

        ````html
        ```
        <img src="example.png">
        ````

        ~~~md
        ![another](inside.png)
        ~~~

            <img src="indented.png">
        >     ![quoted](https://user-images.githubusercontent.com/1/example.png)
        """#
        let comment = GitHubMarkup("""
        \(examples)

        <!-- hidden
        <img src="hidden.png"> -->
        <script><img src="ignored.png"></script>
        <img src="real.png" alt="Real">
        """, links: links)
        #expect(comment.images.map(\.label) == ["Real"])
        #expect(comment.text == examples)
    }

    @Test func unsafeDestinationsAndAttributeContentsCannotAddLinks() {
        let comment = GitHubMarkup("""
        <a href="javascript:run()">Keep this label</a>
        <img title='src="https://example.org/fake"' alt="[bait](https://example.org)">
        [<img src="file:///private" alt="Local">](mrreview://open)
        ![Credentials](https://name@example.org/image.png)
        """, links: links)
        #expect(comment.text == "Keep this label")
        #expect(comment.images.map(\.label) == [
            "[bait](https://example.org)",
            "Local",
            "Credentials",
        ])
        #expect(comment.images.allSatisfy { $0.source == nil && $0.link == nil })
    }

    @Test func unrelatedMarkupAndIncompleteInputStayReadable() {
        let source = "Use Box<T> and <https://example.org> here.\n<img alt=\"missing"
        let comment = GitHubMarkup(source, links: .web)
        #expect(comment.text == source)
        #expect(comment.images.isEmpty)
    }
}
