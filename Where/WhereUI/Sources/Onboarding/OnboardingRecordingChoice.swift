import LifecycleKit
import SFSafeSymbols
import SwiftUI
@_spi(Testing) import WhereCore

struct OnboardingRecordingChoice: View {
    let flow: OnboardingFlowModel
    @Environment(WhereModel.self) private var model

    var body: some View {
        OnboardingScreen(
            title: String(localized: recordingTitle),
            detail: String(localized: .onboardingRecordingDescription),
        ) {
            OnboardingRecordingDeviceIcon(kind: flow.installationContext.currentDevice.kind)
            Spacer(minLength: 0)
            OnboardingRecordingSettings(flow: flow)
                .disabled(isRecordingChoiceDisabled)
        } actions: {
            OnboardingAction(title: .onboardingContinue) { flow.finish(using: model) }
                .disabled(isRecordingChoiceDisabled)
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
                    Circle().fill(stylesheet.onboarding.controlBackgroundColor)
                } else {
                    Circle().fill(.regularMaterial)
                }
            }
            .accessibilityHidden(true)
    }
}

private struct OnboardingRecordingSettings: View {
    @Bindable var flow: OnboardingFlowModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.small) {
            Text(String(localized: .settingsDevicesName))
                .accessibilityHidden(true)
            TextField(
                String(localized: .settingsDevicesName),
                text: $flow.deviceName,
                prompt: Text(flow.installationContext.currentDevice.modelName),
                axis: dynamicTypeSize.isAccessibilitySize ? .vertical : .horizontal,
            )
            .textFieldStyle(.roundedBorder)
            .fixedSize(horizontal: false, vertical: true)
            .submitLabel(.done)
            .disabled(flow.installationContext.automaticRecordingEnabled != nil)
            OnboardingRecordingDiscovery(discovery: flow.deviceDiscovery)
            Toggle(
                String(localized: .settingsDevicesAutomaticRecording),
                isOn: $flow.recordingEnabled,
            )
            Text(recordingRecommendation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let error = flow.confirmationError {
                Label(error, systemSymbol: .exclamationmarkTriangle)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(stylesheet.onboarding.padding)
        .background(
            stylesheet.onboarding.controlBackgroundColor,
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
