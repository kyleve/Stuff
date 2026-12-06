import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ReaderTests {
    @Test func invalidLinkDoesNotReplaceSelection() throws {
        let navigation = ReviewNavigation()
        navigation.selection = "first"
        try navigation.open(#require(URL(string: "mrreview://plan/other/page?host=untrusted")))
        #expect(navigation.selection == "first")
        #expect(navigation.message != nil)
    }
}
