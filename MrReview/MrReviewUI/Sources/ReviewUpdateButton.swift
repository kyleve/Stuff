import SwiftUI

#if targetEnvironment(macCatalyst)
    extension EnvironmentValues {
        @Entry public var checkForReviewUpdates: (@MainActor @Sendable () -> Void)?
    }
#endif

/// The app supplies Sparkle. The mini can report a mismatch, but it cannot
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
            if let page = URL(string: "https://kyleve.github.io/Stuff/apps/mrreview/") {
                Link("Open InstallerKit", destination: page)
            }
        #endif
    }
}
