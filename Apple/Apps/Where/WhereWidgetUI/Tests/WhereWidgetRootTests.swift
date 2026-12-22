import BroadwayUI
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
import WherePresentation
import WhereWidgetUI

@MainActor
struct WhereWidgetRootTests {
    @Test func publishedThemeAndAppearancesReachHostedContent() throws {
        let appearance = RegionAppearance(color: .pink, emoji: "🎸", symbolName: .starFill)
        let read = Read()
        let host = UIHostingController(rootView: Probe(read: read)
            .whereWidgetRoot(theme: .alternate, appearances: [.california: appearance]))

        try show(host) { _ in
            try waitFor { read.value != nil }
            #expect(read.value?.theme == .alternate)
            #expect(read.value?.emoji == appearance.emoji)
        }
    }

    private struct Presentation: Equatable {
        let theme: WhereTheme
        let emoji: String
    }

    private final class Read {
        var value: Presentation?
    }

    private struct Probe: View {
        let read: Read
        @Environment(\.bContext) private var context
        @Environment(\.regionStyles) private var regionStyles

        var body: some View {
            let presentation = Presentation(
                theme: context.themes[WhereTheme.self],
                emoji: regionStyles.style(for: .california).emoji,
            )
            Color.clear
                .onChange(of: presentation, initial: true) { _, value in read.value = value }
        }
    }
}
