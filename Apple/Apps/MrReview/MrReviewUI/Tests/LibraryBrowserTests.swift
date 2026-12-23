import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct LibraryBrowserTests {
    @Test func syncRemainsOneAccessibleControlInANarrowSidebar() async throws {
        let status = InboxStatus(
            connection: .interrupted(URLError(.notConnectedToInternet)),
            showingSaved: false,
            page: nil,
            problems: ["A discussion changed."],
        )
        let width = MrReviewStylesheet.default.columns.inbox
        let host = UIHostingController(rootView: NavigationStack {
            Text("Home").toolbar {
                ToolbarItem(placement: .primaryAction) { InboxRefresh(status: status, refresh: {}) }
            }
        }
        .frame(width: width)
        .reviewRoot()
        .dynamicTypeSize(.accessibility5))
        try await show(host) { _ in
            let window = try #require(host.view.window)
            try await activateHostedButton("Interrupted sync and issue count", in: host.view) {
                $0.contains("Sync interrupted") && $0.contains("2 issues")
            }
            try await waitForHostedState("Open the interrupted sync details", in: window) {
                hostedAccessibilityObjects(in: window).contains {
                    $0.accessibilityLabel?.contains("A discussion changed.") == true
                }
            }
        }
    }

    @Test func retryInEitherLibraryTabRestoresTheListInPlace() async throws {
        let model = LibraryFixture()
        let host = UIHostingController(rootView: BrowserHost(model: model).reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            for tab in [LibraryTab.home, .all] {
                if tab == .all {
                    try await activateHostedButton("All reviews", in: window) {
                        $0.contains("All reviews")
                    }
                    try await waitForAsync { model.tab == .all }
                }
                model.offline = true
                try await activateHostedButton("Retry connection", in: window) {
                    $0.contains("Retry")
                }
                try await waitForHostedState("Restore the active list", in: host.view) {
                    !model.offline && !hostedAccessibilityObjects(in: host.view).contains {
                        $0.accessibilityTraits.contains(.button) &&
                            $0.accessibilityLabel?.contains("Retry") == true &&
                            $0.accessibilityFrame.intersects(window.bounds)
                    }
                }
                #expect(model.tab == tab)
            }
        }
    }

    @Test func libraryOnlyTimeoutRemainsActionableBesideAHealthyReader() async throws {
        let model = LibraryFixture()
        let host = UIHostingController(rootView: LibraryList(selection: .constant(nil)) {
            Text("Saved reviews")
        }
        .modifier(LibraryNotice(notice: OfflineToast(context: .library, retry: {
            model.refreshed = true
        }), shared: false))
        .environment(\.toastOwner, .review)
        .reviewRoot())
        try await show(host) { _ in
            try await activateHostedButton("Retry Home", in: host.view) { $0.contains("Retry") }
            try await waitForAsync { model.refreshed }
        }
    }

    @Test func sharedOutageHasOnlyOneRetryInASplitWindow() async throws {
        let notice = OfflineToast(context: .library) {}
        let host = UIHostingController(rootView: HStack {
            LibraryList(selection: .constant(nil)) { Text("Saved reviews") }
                .modifier(LibraryNotice(notice: notice, shared: true))
            ReviewBottomBar().environment(\.offlineToast, notice)
        }
        .environment(\.toastOwner, .review)
        .reviewRoot())
        try await show(host) { _ in
            try await waitForHostedState("One Retry", in: host.view) {
                hostedAccessibilityObjects(in: host.view).count {
                    $0.accessibilityTraits.contains(.button) &&
                        $0.accessibilityLabel?.contains("Retry") == true
                } == 1
            }
        }
    }

    @Test func manualRefreshUsesTheToolbarUntilTheScanFinishes() async throws {
        let status = InboxStatus(
            connection: .current(.init()),
            showingSaved: false,
            page: InboxPage(
                revision: "saved",
                next: nil,
                rows: [],
                refreshed: .distantPast,
                issues: [],
                emptySelection: false,
                refreshing: false,
            ),
            problems: [],
        )
        var release: CheckedContinuation<Void, Never>?
        let host = UIHostingController(rootView: NavigationStack {
            Text("Home").toolbar {
                ToolbarItem(placement: .primaryAction) {
                    InboxRefresh(status: status) {
                        await withCheckedContinuation { release = $0 }
                    }
                }
            }
        }.reviewRoot())
        try await show(host) { _ in
            defer { release?.resume() }
            @MainActor func labels() -> [String] {
                hostedAccessibilityObjects(in: host.view)
                    .filter { $0.accessibilityTraits.contains(.button) }
                    .compactMap(\.accessibilityLabel)
            }
            try await activateHostedButton("Refresh", in: host.view) { $0 == "Refresh" }
            try await waitForHostedState("Show active refresh", in: host.view) {
                release != nil && labels().contains("Refreshing reviews…")
            }
            release?.resume()
            release = nil
            try await waitForHostedState("Return to the idle toolbar", in: host.view) {
                labels().contains("Refresh") && !labels().contains("Refreshing reviews…")
            }
            #expect(!labels().contains { $0.contains("Checked") })
        }
    }

    @Test func showingCountsAndFocusPreservesTheReaderUntilChoosingAStackMember() async throws {
        let navigation = ReviewNavigation()
        navigation.selection = .plan("offline")
        let listing = try #require(InboxExample.listings.first)
        var opened: LibraryIdentity?
        let host = UIHostingController(rootView: NavigationStack {
            List {
                PullSection(listing: listing, query: "") { opened = $0 }
            }
        }
        .environment(\.libraryNavigation, navigation)
        .reviewListPreviews(InboxExample.index, navigation: navigation) { opened = $0 }
        .reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            @MainActor func press(_ title: String) async throws {
                try await activateHostedButton(title, in: window) { $0.contains(title) }
            }

            for (button, page) in [
                ("84 additions", ReviewPreview.Page.changes),
                ("2 focus areas", .focus),
            ] {
                try await press(button)
                try await waitForHostedState("Open \(button)", in: window) {
                    navigation.preview == InboxExample.preview(page) && host
                        .presentedViewController?.view.window != nil
                }
                try await press(page == .changes ? "Close" : "Done")
                try await waitForHostedState("Close \(button)", in: window) {
                    navigation.preview == nil && host.presentedViewController == nil
                }
                #expect(navigation.selection == .plan("offline"))
                #expect(opened == nil)
            }
            try await press("84 additions")
            try await press("Open review")
            try await waitForHostedState("Open from change breakdown", in: window) {
                navigation.preview == nil && host.presentedViewController == nil
            }
            #expect(opened == InboxExample.preview(.changes).identity)
            opened = nil
            try await press("Stack 2 of 2")
            try await press("#32 · Recover queued downloads")
            try await waitForHostedState("Switch stack member", in: window) {
                navigation.preview == nil && host.presentedViewController == nil
            }
            #expect(opened == .pull(
                PullID(repository: "example/Guides", number: 32),
                InboxExample.registration,
            ))
        }
    }

    @Test func phoneSheetFitsBothShortAndMixedChangeTables() async throws {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return }
        @MainActor func presentedHeight(_ index: ReviewListIndex) async throws -> CGFloat {
            let navigation = ReviewNavigation()
            let listing = try #require(InboxExample.listings.first)
            let host = UIHostingController(rootView: NavigationStack {
                List {
                    PullSection(listing: listing, query: "") { _ in }
                }
            }
            .environment(\.libraryNavigation, navigation)
            .reviewListPreviews(index, navigation: navigation) { _ in }
            .reviewRoot())
            var height: CGFloat = 0
            try await show(host) { _ in
                let window = try #require(host.view.window)
                try await activateHostedButton("App code", in: window) { $0.contains("App code") }
                try await waitForHostedState("Fit the change sheet to the table", in: window) {
                    guard let sheet = host.presentedViewController,
                          sheet.view.window != nil,
                          sheet.transitionCoordinator == nil else { return false }
                    let elements = hostedAccessibilityObjects(in: sheet.view)
                    guard let total = elements
                        .first(where: { $0.accessibilityLabel?.hasPrefix("Total, ") == true }),
                        let button = elements
                            .first(where: { $0.accessibilityLabel == "Open review" })
                    else { return false }
                    return total.accessibilityFrame.maxY < button.accessibilityFrame.minY &&
                        button.accessibilityFrame.maxY <= window.bounds.maxY
                }
                let sheet = try #require(host.presentedViewController)
                height = sheet.view.bounds.height
                #expect(height < window.bounds.height)
                navigation.preview = nil
                try await waitForAsync { host.presentedViewController == nil }
            }
            return height
        }
        let short = try await presentedHeight(InboxExample.index)
        let mixed = try await presentedHeight(InboxExample.mixedChanges)
        #expect(mixed > short)
    }

    @Test func reselectingAPlanReturnsFromTheNestedReaderAndClearsTheDraft() {
        let navigation = ReviewNavigation()
        navigation.showOutbox("offline", association: nil)
        navigation.path = [.plan(.init(reviewID: "offline", pageID: "first"))]
        navigation.showListedPlan("offline")
        #expect(navigation.selection == .plan("offline"))
        #expect(navigation.path.isEmpty)
        #expect(!navigation.openOutbox)
        #expect(!navigation.fromInbox)
    }

    @Test(.serialized, arguments: [UIUserInterfaceSizeClass.compact, .regular])
    func tabsReturnToTheOriginatingListAfterOpeningAReview(
        width: UIUserInterfaceSizeClass,
    ) async throws {
        let model = LibraryFixture()
        let host = UIHostingController(rootView: BrowserHost(model: model).reviewRoot())
        host.traitOverrides.horizontalSizeClass = width
        try await show(host) { _ in
            let window = try #require(host.view.window)
            @MainActor func press(_ title: String) async throws {
                try await activateHostedButton(title, in: window) { $0.contains(title) }
            }
            @MainActor func visible(_ label: String) async throws {
                try await waitForHostedState(label, in: window) {
                    hostedAccessibilityObjects(in: host.view).contains {
                        $0.accessibilityLabel?.contains(label) == true &&
                            $0.accessibilityFrame.intersects(window.bounds)
                    }
                }
            }

            @MainActor func searchField() async throws -> UITextField {
                var field: UITextField?
                try await waitForHostedState("Search the library", in: window) {
                    field = hostedAccessibilityObjects(in: host.view)
                        .compactMap { $0 as? UITextField }
                        .first { field in
                            field.window === window &&
                                field.convert(field.bounds, to: window).intersects(window.bounds)
                        }
                    return field != nil
                }
                return try #require(field)
            }

            try await visible("Resume on Home")
            let search = try await searchField()
            #expect(search.becomeFirstResponder())
            search.insertText("library")
            try await waitForAsync { model.query == "library" }
            search.resignFirstResponder()
            try await press("All reviews")
            try await visible("No matching plans.")
            #expect(model.tab == .all)
            let sharedSearch = try await searchField()
            #expect(sharedSearch.text == "library")
            try await press("Clear search")
            try await press("Keep articles offline")
            try await visible("Reading offline")
            #expect(model.navigation.selection == .plan("offline"))
            try await press("Library")
            try await visible("Keep articles offline")
            #expect(model.tab == .all)
            #expect(model.query.isEmpty)
            try await press("Home")
            try await waitForAsync { model.tab == .home }
            try await visible("Resume on Home")
            try await press("Resume on Home")
            try await visible("Reading active")
            try await press("Library")
            try await visible("Resume on Home")
            #expect(model.tab == .home)
            try await press("Sync interrupted")
            try await press("Refresh")
            try await waitForAsync { model.refreshed }
        }
    }
}

@MainActor @Observable
private final class LibraryFixture {
    let navigation = ReviewNavigation()
    var tab = LibraryTab.home
    var query = ""
    var refreshed = false
    var offline = true
}

private struct BrowserHost: View {
    @Bindable var model: LibraryFixture

    var body: some View {
        @Bindable var navigation = model.navigation
        ReviewSplit(navigation: navigation) {
            LibraryBrowser(
                tab: $model.tab,
                selection: $navigation.selection,
                query: $model.query,
            ) { tab in
                if tab == .home {
                    Button("Resume on Home") {
                        navigation.showOutbox("active", association: nil)
                    }
                } else {
                    SidebarPlans(
                        reviews: InboxExample.plans.filter { $0.matchesLibraryQuery(model.query) },
                        query: model.query,
                        checked: true,
                        open: {
                            if case let .plan(id) = $0 {
                                navigation.showListedPlan(id)
                            }
                        },
                    )
                }
            }
            .environment(\.offlineToast, model.offline ? OfflineToast(context: .library, retry: {
                model.offline = false
            }) : nil)
            .toolbar {
                LibraryActions(
                    tab: model.tab,
                    open: {},
                    status: InboxStatus(
                        connection: model
                            .offline ? .interrupted(URLError(.notConnectedToInternet)) :
                            .current(.init()),
                        showingSaved: false,
                        page: nil,
                        problems: [],
                    ),
                    access: InboxExample.registration,
                    refresh: { model.refreshed = true },
                    settings: {},
                )
            }
        } detail: {
            NavigationStack(path: $navigation.path) {
                if case let .plan(id) = navigation.selection {
                    Text("Reading \(id)")
                }
            }
        }
    }
}
