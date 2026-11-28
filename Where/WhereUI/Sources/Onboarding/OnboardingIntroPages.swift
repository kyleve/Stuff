import LifecycleKit
import SwiftUI
import UniformTypeIdentifiers
@_spi(Testing) import WhereCore

struct OnboardingIntroPages: View {
    @Bindable var flow: OnboardingFlowModel
    @Environment(WhereModel.self) private var model
    @Environment(\.stylesheet) private var stylesheet
    private let pages = OnboardingPage.all

    var body: some View {
        VStack(spacing: stylesheet.spacing.medium) {
            TabView(selection: $flow.page) {
                ForEach(pages.indices, id: \.self) { index in
                    // Keep headings below the native pager's top edge treatment.
                    OnboardingIntroPage(
                        page: pages[index],
                        privacy: model.diagnosticReporting.effectiveConfiguration,
                    )
                    .padding(.top, stylesheet.onboarding.padding)
                    .padding(.bottom, stylesheet.onboarding.pageIndicatorClearance)
                    .tag(index)
                    .padding(.horizontal, stylesheet.spacing.xxxLarge)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingIntroFooter(flow: flow, pageCount: pages.count, model: model)
        }
        .scrollEdgeEffectHidden()
        .fileImporter(
            isPresented: $flow.showImporter,
            allowedContentTypes: [.zip],
            onCompletion: flow.handleRestoreSelection,
        )
        .confirmationDialog(
            String(localized: .settingsBackupImportStrategyTitle),
            isPresented: $flow.showRestoreStrategyDialog,
            titleVisibility: .visible,
            presenting: flow.restoreSelection.selectedURL,
        ) { _ in
            Button(String(localized: .onboardingRestoreMergeRecommended)) {
                flow.chooseRestoreStrategy(OnboardingRestoreSelection.recommendedStrategy)
            }
            Button(String(localized: .settingsBackupReplace), role: .destructive) {
                flow.chooseRestoreStrategy(.replace)
            }
            Button(String(localized: .settingsDataCancel), role: .cancel) {
                flow.discardPendingRestore()
            }
        } message: { _ in
            Text(String(localized: .settingsBackupImportStrategyMessage))
        }
        .alert(
            flow.failureTitle,
            isPresented: $flow.intro.isShowingFailure,
            presenting: flow.intro.failure,
        ) { _ in
            Button(String(localized: .commonOk), role: .cancel) {}
        } message: { failure in
            // Formatted here rather than stored: the state keeps the error
            // itself, so nothing has to decide how to say it before it's shown.
            Text(failure.error.localizedDescription)
        }
    }
}

private struct OnboardingIntroFooter: View {
    let flow: OnboardingFlowModel
    let pageCount: Int
    let model: WhereModel
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        OnboardingFooter {
            OnboardingAction(title: .onboardingContinue) {
                withAnimation(stylesheet.motion.reducedReveal) {
                    flow.advanceIntro(pageCount: pageCount)
                }
            }

            OnboardingIntroSecondaryActions(flow: flow, model: model)
                .font(.subheadline)
        }
        .disabled(flow.intro.isBuildingDemo)
    }
}

private struct OnboardingIntroSecondaryActions: View {
    let flow: OnboardingFlowModel
    let model: WhereModel

    var body: some View {
        OnboardingAction(title: .onboardingRestoreBackup, prominence: .secondary) {
            flow.showImporter = true
        }
        OnboardingAction(title: .onboardingTryDemo, prominence: .secondary) {
            flow.enterDemoMode(using: model)
        }
    }
}

#if DEBUG
    #Preview("Intro and restore") {
        OnboardingView(
            gate: LifecycleGateHandle(id: LaunchStepID.onboarding, reason: .userForeground),
            installationContext: .testing,
        )
        .environment(PreviewSupport.onboardingModel())
        .whereBroadwayRoot()
    }
#endif
