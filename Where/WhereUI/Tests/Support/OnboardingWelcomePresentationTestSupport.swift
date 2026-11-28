import Observation
import SwiftUI
@testable import WhereUI

@MainActor
@Observable
final class OnboardingWelcomePresentationTestSupport {
    let model = OnboardingWelcomeModel()
    var destination = OnboardingWelcomePresentation.Destination.preparing
    var visible = true
    var contentAppeared = false
    var renderedDestination: OnboardingWelcomePresentation.Destination?
    var revealCount = 0

    struct Root: View {
        let support: OnboardingWelcomePresentationTestSupport

        var body: some View {
            Color.blue
                .onAppear { support.contentAppeared = true }
                .modifier(OnboardingWelcomePresentation(
                    model: support.model,
                    destination: support.destination,
                    isPresentationVisible: support.visible,
                    onReveal: { support.revealCount += 1 },
                ))
                .onChange(of: support.destination, initial: true) { _, destination in
                    support.renderedDestination = destination
                }
                .whereBroadwayRoot()
        }
    }
}
