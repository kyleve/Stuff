import SFSafeSymbols
import SwiftUI

struct OnboardingLocationAccess: View {
    let step: OnboardingFlowModel.LocationStep
    let isRestoring: Bool
    let onContinue: () -> Void
    let onBack: () -> Void

    var body: some View {
        OnboardingScreen(
            title: String(localized: .onboardingLocationTitle),
            detail: String(localized: .onboardingLocationDescription),
        ) {
            OnboardingSymbol(symbol: .locationFill)
            Spacer(minLength: 0)
            LocationGuidance(step: step)
        } actions: {
            OnboardingAction(title: actionTitle, action: onContinue)
            OnboardingAction(title: .onboardingBack, prominence: .secondary, action: onBack)
        }
    }

    private var actionTitle: LocalizedStringResource {
        switch step {
            case .request: .onboardingContinue
            case .review:
                isRestoring ? .onboardingLocationRestore : .onboardingLocationFinish
        }
    }
}

private struct LocationGuidance: View {
    let step: OnboardingFlowModel.LocationStep
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.small) {
            Text(.onboardingLocationAlways).font(.headline)
            Text(step == .request ? .onboardingLocationRequest : .onboardingLocationReview)
            Text(.onboardingLocationManual).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(stylesheet.onboarding.padding)
        .background(
            stylesheet.onboarding.controlBackgroundColor,
            in: .rect(cornerRadius: stylesheet.onboarding.cornerRadius),
        )
    }
}

#if DEBUG
    #Preview {
        OnboardingLocationAccess(step: .request, isRestoring: true, onContinue: {}, onBack: {})
            .background(OnboardingBackground())
            .whereBroadwayRoot()
    }
#endif
