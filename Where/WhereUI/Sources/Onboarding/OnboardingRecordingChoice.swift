import LifecycleKit
import SFSafeSymbols
import SwiftUI
@_spi(Testing) import WhereCore

struct OnboardingRecordingChoice: View {
    let flow: OnboardingFlowModel
    @Environment(WhereModel.self) private var model
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: stylesheet.spacing.xxxLarge) {
                    Spacer(minLength: 0)
                    OnboardingHeader(
                        title: String(localized: recordingTitle),
                        detail: String(localized: .onboardingRecordingDescription),
                    )
                    OnboardingRecordingDeviceIcon(kind: flow.installationContext.currentDevice.kind)
                    Spacer(minLength: 0)

                    VStack(spacing: stylesheet.spacing.large) {
                        OnboardingRecordingSettings(flow: flow)
                    }
                    .disabled(isRecordingChoiceDisabled)
                }
                .padding(.horizontal, stylesheet.spacing.xxxLarge)
                .padding(.bottom, stylesheet.spacing.xxxLarge)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                .whereContentRoot()
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollEdgeEffectHidden()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter {
                OnboardingAction(title: .onboardingContinue) { flow.finish(using: model) }
                    .disabled(isRecordingChoiceDisabled)
            }
        }
        .task { await flow.discoverRecordingDevices(using: model) }
    }

    private var isRecordingChoiceDisabled: Bool {
        flow.isFinishing || model.isCompletingOnboarding || flow.deviceDiscovery == .loading
    }

    private var recordingTitle: LocalizedStringResource {
        switch flow.installationContext.currentDevice.kind {
            case .phone: .onboardingRecordingPhoneTitle
            case .tablet: .onboardingRecordingTabletTitle
            case .computer, .watch, .other: .onboardingRecordingOtherTitle
        }
    }
}

private struct OnboardingRecordingDeviceIcon: View {
    let kind: RecordingDeviceKind
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        Image(systemSymbol: kind.systemSymbol)
            .font(stylesheet.typography.onboardingIcon)
            .foregroundStyle(Color.accentColor)
            .padding(stylesheet.onboarding.padding)
            .background {
                if stylesheet.onboarding.usesOpaqueSurfaces {
                    Circle().fill(Color(uiColor: .secondarySystemGroupedBackground))
                } else {
                    Circle().fill(.regularMaterial)
                }
            }
            .accessibilityHidden(true)
    }
}

private struct OnboardingRecordingSettings: View {
    @Bindable var flow: OnboardingFlowModel
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.small) {
            OnboardingRecordingDiscovery(discovery: flow.deviceDiscovery)
            Toggle(
                String(localized: .settingsDevicesAutomaticRecording),
                isOn: $flow.recordingEnabled,
            )
            Text(recordingRecommendation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(stylesheet.onboarding.padding)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: .rect(cornerRadius: stylesheet.onboarding.cornerRadius),
        )
    }

    private var recordingRecommendation: LocalizedStringResource {
        let recommendsEnabled = if case let .ready(recommendation) = flow.deviceDiscovery {
            recommendation.isEnabled
        } else {
            flow.installationContext.recommendedRecordingEnabled
        }
        if recommendsEnabled {
            return .onboardingRecordingRecommendationOn
        } else {
            return .onboardingRecordingRecommendationOff
        }
    }
}

private struct OnboardingRecordingDiscovery: View {
    let discovery: OnboardingFlowModel.DeviceDiscovery
    @MotionIsStatic private var motionIsStatic

    var body: some View {
        switch discovery {
            case .idle, .loading:
                if motionIsStatic {
                    Label(String(localized: .onboardingRecordingChecking), systemSymbol: .icloud)
                } else {
                    ProgressView(String(localized: .onboardingRecordingChecking))
                }
            case let .ready(recommendation):
                if recommendation.recentRecordingDevice != nil {
                    Label(
                        String(localized: .onboardingRecordingRecent),
                        systemSymbol: .iphoneRadiowavesLeftAndRight,
                    )
                }
            case let .failed(description):
                Label(description, systemSymbol: .icloudSlash)
                    .foregroundStyle(.secondary)
        }
    }
}

#if DEBUG
    #Preview("Recording choice") {
        OnboardingView(
            gate: LifecycleGateHandle(id: LaunchStepID.onboarding, reason: .userForeground),
            installationContext: .testing,
            startsAtRecordingChoice: true,
        )
        .environment(PreviewSupport.onboardingModel())
        .whereBroadwayRoot()
    }
#endif
