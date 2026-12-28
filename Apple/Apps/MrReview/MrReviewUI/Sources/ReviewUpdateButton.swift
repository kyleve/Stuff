import SwiftUI

#if targetEnvironment(macCatalyst)
    extension EnvironmentValues {
        @Entry public var checkForReviewUpdates: (@MainActor @Sendable () -> Void)?
    }
#else
    extension EnvironmentValues {
        @Entry public var reviewUpdatePage: (@MainActor @Sendable (Image?) -> AnyView)?
    }

    struct ReviewUpdatePage: View {
        @Environment(\.reviewUpdatePage) private var page
        @Environment(\.reviewIcons) private var icons
        @Environment(\.reviewStyle) private var style

        var body: some View {
            if let page {
                page(Image(reviewIcon: icons, dark: style.iconPreview.dark))
            } else {
                Text(
                    "This build can’t check for updates. Install a development build from the Mr Review install site to use App Updates.",
                )
                .navigationTitle("App Updates")
            }
        }
    }
#endif

/// The app supplies the updater. The mini can report a mismatch, but it cannot
/// choose where either platform obtains an executable.
struct ReviewUpdateButton: View {
    #if targetEnvironment(macCatalyst)
        @Environment(\.checkForReviewUpdates) private var check
    #endif

    var body: some View {
        #if targetEnvironment(macCatalyst)
            if Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil {
                Button("Check for Updates…") { check?() }
                    .disabled(check == nil)
            } else {
                Text("Install a signed Mac release to use automatic updates.")
            }
        #else
            NavigationLink("App Updates") { ReviewUpdatePage() }
        #endif
    }
}
