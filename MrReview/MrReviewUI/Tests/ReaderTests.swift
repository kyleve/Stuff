import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ReaderTests {
    @Test func invalidLinkDoesNotReplaceSelection() throws {
        let navigation = ReviewNavigation()
        navigation.selection = .plan("first")
        try navigation.open(#require(URL(string: "mrreview://plan/other/page?host=untrusted")))
        #expect(navigation.selection == .plan("first"))
        #expect(navigation.message != nil)
    }
}
