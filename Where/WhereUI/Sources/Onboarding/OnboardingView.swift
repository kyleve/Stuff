import LifecycleKit
import PeriscopeCore
import SnapshotKit
import SwiftUI
@_spi(Testing) import WhereCore

/// The first-run launch gate. A new installation can join an existing history.
/// Once the store is accessible, check for saved regions before offering a picker.
/// Each installation still needs its own recording choice and permission review.
///
/// Region and device discovery share the store that `WhereModel.resolveScope()`
/// uses at Finish. Launch builds the session only after this gate completes.
public struct OnboardingView: View {
    // The model is onboarding's whole world: it persists the app-level
    // `hasOnboarded` flag and vends the scope this flow creates. There is no
    // session to hand in — nothing has built one yet.
    @Environment(WhereModel.self) private var model
    @Environment(\.stylesheet) private var stylesheet
    @State private var flow: OnboardingFlowModel

    public init(
        gate: LifecycleGateHandle,
        installationContext: InstallationRecordingContext,
    ) {
        self.init(
            gate: gate,
            installationContext: installationContext,
            startsAtRecordingChoice: false,
            initialTheme: .standard,
        )
    }

    /// Internal composition/test initializer. A restored installation whose
    /// backed-up onboarding flag arrived without this non-backed-up context
    /// skips to the device-specific verification page; snapshots use the same
    /// route to capture that page directly.
    init(
        gate: LifecycleGateHandle,
        installationContext: InstallationRecordingContext,
        startsAtRecordingChoice: Bool,
        initialTheme: WhereTheme = .standard,
    ) {
        _flow = State(initialValue: OnboardingFlowModel(
            gate: gate,
            installationContext: installationContext,
            startsAtRecordingChoice: startsAtRecordingChoice,
            initialTheme: initialTheme,
        ))
    }

    #if DEBUG
        private init(flow: OnboardingFlowModel) {
            _flow = State(initialValue: flow)
        }
    #endif

    public var body: some View {
        Group {
            switch flow.phase {
                case .intro: OnboardingIntroScreen(flow: flow)
                case .theme:
                    OnboardingThemeSelectionView(
                        selection: flow.theme,
                        onSelect: { flow.selectTheme($0, using: model) },
                        onContinue: { flow.continueAfterThemeSelection(using: model) },
                    )
                    .disabled(model.isCompletingOnboarding)
                case .checkingRegions:
                    AppIconLoadingView(caption: String(localized: .onboardingRegionsChecking))
                case let .regionNotice(notice):
                    OnboardingRegionNotice(notice: notice) {
                        flow.continueAfterNotice(notice, using: model)
                    }
                    .disabled(model.isCompletingOnboarding)
                case .pickRegions:
                    OnboardingRegionSelection(flow: flow)
                        .disabled(model.isCompletingOnboarding)
                case .customize:
                    OnboardingRegionCustomization(flow: flow)
                        .disabled(model.isCompletingOnboarding)
                case .recording: OnboardingRecordingChoice(flow: flow)
                case let .locationAccess(step):
                    OnboardingLocationAccess(
                        step: step,
                        isRestoring: flow.restoreSelection.readyImport != nil,
                        onContinue: {
                            flow.continueSetup(from: .locationAccess(step), using: model)
                        },
                        onBack: { flow.phase = .recording },
                    )
                    .disabled(flow.isFinishing || model.isCompletingOnboarding)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(OnboardingBackground())
        .animation(stylesheet.motion.reducedReveal, value: flow.phase)
        .onDisappear { flow.discardPendingRestore() }
        // Log View Mode: reveal an inspect badge for onboarding events (region
        // commit / backup restore). A no-op in release.
        .debugLogInspectable(WhereLog.session(OnboardingViewLog.self))
    }
}

private struct OnboardingIntroScreen: View {
    let flow: OnboardingFlowModel

    var body: some View {
        switch flow.intro.activity {
            case .buildingDemo:
                // The launch splash, captioned for the work: entering demo mode
                // ends in a relaunch through that same splash, so borrowing it
                // here makes the whole entry read as one continuous wait rather
                // than two unrelated screens.
                LaunchSplashView(caption: .work(
                    title: String(localized: .demoBuildingTitle),
                    subtitle: String(localized: .demoBuildingSubtitle),
                ))
            case let .restoringBackup(progress):
                OnboardingRestoreProgressView(progress: progress)
            case .browsing, .failed:
                OnboardingIntroPages(flow: flow)
        }
    }
}

private struct OnboardingRestoreProgressView: View {
    let progress: OnboardingIntroState.RestoreProgress
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        AppIconLoadingView {
            VStack(spacing: stylesheet.spacing.small) {
                Text(progress.caption)
                switch progress {
                    case .preparing, .finishing:
                        ProgressView()
                    case let .records(fraction):
                        let percent = Text(
                            fraction,
                            format: .percent.precision(.fractionLength(0)).rounded(rule: .down),
                        )
                        ProgressView(value: fraction)
                            .frame(maxWidth: stylesheet.onboarding.restoreProgressWidth)
                            .accessibilityValue(percent)
                        percent.monospacedDigit().accessibilityHidden(true)
                }
            }
            .padding(.horizontal, stylesheet.onboarding.padding)
        }
    }
}

private struct OnboardingRegionNotice: View {
    let notice: OnboardingFlowModel.RegionNotice
    let onContinue: () -> Void

    var body: some View {
        OnboardingScreen(title: String(localized: title), detail: String(localized: detail)) {
            OnboardingSymbol(symbol: .map)
            Spacer(minLength: 0)
        } actions: {
            OnboardingAction(title: actionTitle, action: onContinue)
        }
    }

    private var title: LocalizedStringResource {
        switch notice.reason {
            case .readFailed: .onboardingRegionsReadErrorTitle
            case .saveFailed: .onboardingRegionsSaveErrorTitle
            case .historyChanged: .onboardingRegionsChangedTitle
        }
    }

    private var detail: LocalizedStringResource {
        switch notice.reason {
            case .readFailed: .onboardingRegionsReadErrorDetail
            case .saveFailed: .onboardingRegionsSaveErrorDetail
            case .historyChanged: .onboardingRegionsChangedDetail
        }
    }

    private var actionTitle: LocalizedStringResource {
        switch notice.reason {
            case .readFailed, .saveFailed: .commonRetry
            case .historyChanged: .onboardingContinue
        }
    }
}

private struct OnboardingRegionSelection: View {
    let flow: OnboardingFlowModel
    @Environment(WhereModel.self) private var model

    private var actionTitle: LocalizedStringResource {
        flow.selection.hasSelection ? .onboardingNext : .onboardingContinue
    }

    var body: some View {
        NavigationStack {
            RegionPickerView(draft: flow.selection, presentation: .onboarding)
                .scrollContentBackground(.hidden)
                .containerBackground(.clear, for: .navigation)
                .navigationTitle(String(localized: .onboardingRegionsHeading))
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    OnboardingFooter {
                        OnboardingAction(title: actionTitle) {
                            flow.continueAfterRegions(from: .pickRegions, using: model)
                        }
                    }
                }
        }
    }
}

private struct OnboardingRegionCustomization: View {
    let flow: OnboardingFlowModel
    @Environment(WhereModel.self) private var model

    var body: some View {
        NavigationStack {
            RegionCustomizationSteps(
                draft: flow.selection,
                onBack: { flow.phase = .pickRegions },
                onFinish: { flow.continueAfterRegions(from: .customize, using: model) },
            ) { region, appearance in
                RegionAppearanceEditor(
                    region: region,
                    appearance: appearance,
                    sectionStyle: OnboardingRegionSectionStyle(),
                )
                .containerBackground(.clear, for: .navigation)
            } controls: { actions in
                OnboardingRegionControls(actions: actions)
            }
        }
    }
}

private struct OnboardingRegionSectionStyle: ViewModifier {
    @Environment(\.stylesheet.onboarding) private var style

    func body(content: Content) -> some View {
        content
            .padding(style.padding)
            .background(style.controlBackgroundColor, in: .rect(cornerRadius: style.cornerRadius))
    }
}

private struct OnboardingRegionControls: ViewModifier {
    let actions: RegionCustomizationActions

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter {
                OnboardingAction(title: actions.nextTitle, action: actions.next)
                OnboardingAction(
                    title: .onboardingBack,
                    prominence: .secondary,
                    action: actions.back,
                )
            }
        }
    }
}

/// What the onboarding intro is doing, and how it went.
///
/// One value rather than a pair of "is running" flags beside a loose error:
/// restoring a backup and building a demo each take over the whole screen, so
/// only one can be underway, and a failure always belongs to whichever one
/// produced it. As separate properties, "restoring *and* building" and "failed
/// with no error" were both spellable.
///
/// `@Observable` for the same reason `SaveErrorAlertState` is: the activity
/// stays the single source of truth while `isShowingFailure` gives
/// `.alert(isPresented:)` the binding it wants, without a closure-built
/// `Binding` in the view.
@Observable
final class OnboardingIntroState {
    /// The long task the intro is running, if any.
    enum Activity {
        case browsing
        case restoringBackup(RestoreProgress)
        case buildingDemo
        case failed(Failure)
    }

    enum RestoreProgress: Equatable {
        case preparing
        case records(Double)
        case finishing

        var caption: LocalizedStringResource {
            switch self {
                case .preparing: .onboardingRestorePreparing
                case .records: .onboardingRestoring
                case .finishing: .onboardingRestoreFinishing
            }
        }
    }

    /// A task that didn't finish. Holds the error itself rather than a
    /// message, so the view formats it where it presents it — and anything
    /// else that wants to inspect it still can.
    struct Failure {
        /// Which of the intro's two ways forward failed, since they say
        /// different things about it.
        enum Flow: Equatable {
            case restoreBackup
            case demo

            var title: String {
                switch self {
                    case .restoreBackup: String(localized: .onboardingRestoreErrorTitle)
                    case .demo: String(localized: .onboardingDemoErrorTitle)
                }
            }
        }

        let flow: Flow
        let error: any Error
    }

    var activity: Activity = .browsing

    var isBuildingDemo: Bool {
        switch activity {
            case .buildingDemo: true
            case .browsing, .restoringBackup, .failed: false
        }
    }

    var failure: Failure? {
        switch activity {
            case let .failed(failure): failure
            case .browsing, .buildingDemo, .restoringBackup: nil
        }
    }

    /// Drives the failure alert. Dismissing it returns the intro to browsing,
    /// which is the only way `activity` leaves `.failed`.
    var isShowingFailure: Bool {
        get { failure != nil }
        set {
            if !newValue {
                activity = .browsing
            }
        }
    }
}

/// One page of the onboarding intro. A plain value (not a view) so the page
/// list reads declaratively and stays easy to reorder.
struct OnboardingPage: Identifiable {
    enum ID: Hashable {
        case welcome
        case automatic
        case privacy
    }

    let id: ID
    let title: String
    let description: String

    static let all: [OnboardingPage] = [
        OnboardingPage(
            id: .welcome,
            title: String(localized: .onboardingWelcomeTitle),
            description: String(localized: .onboardingWelcomeDescription),
        ),
        OnboardingPage(
            id: .automatic,
            title: String(localized: .onboardingAutomaticTitle),
            description: String(localized: .onboardingAutomaticDescription),
        ),
        OnboardingPage(
            id: .privacy,
            title: String(localized: .onboardingPrivacyTitle),
            description: String(localized: .onboardingPrivacyDescription),
        ),
    ]
}

#if DEBUG
    extension OnboardingView: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            [
                welcomeSnapshot(name: "Default", configurations: .phoneLightDark + [
                    SnapshotConfiguration(dynamicType: .accessibility5, device: .iPhone),
                    SnapshotConfiguration(contrast: .increased, device: .iPhone),
                    SnapshotConfiguration(device: .iPhone, snapshotType: .accessibility),
                    SnapshotConfiguration(device: .iPad),
                    SnapshotConfiguration(device: .iPad, snapshotType: .accessibility),
                    // The wider text column has its own pager/footer fit at AX5.
                    SnapshotConfiguration(dynamicType: .accessibility5, device: .iPad),
                ]),
                welcomeSnapshot(
                    name: "Canada",
                    configurations: .phoneLightDark,
                    locale: PreviewSupport.canadianOnboardingLocale,
                ),
                welcomeSnapshot(
                    name: "ReduceTransparency",
                    configurations: .phoneLightDark,
                    reduceTransparency: true,
                ),
                phaseSnapshot(name: "Automatic", phase: .intro, page: 1),
                phaseSnapshot(name: "Privacy", phase: .intro, page: 2),
                phaseSnapshot(
                    name: "Restoring",
                    phase: .intro,
                    restoreProgress: .records(0.42),
                ),
                phaseSnapshot(name: "LocationAccess", phase: .locationAccess(.request)),
                whereThemeSnapshot(
                    name: "LocationReview",
                    configurations: [SnapshotConfiguration(device: .iPhoneFullContent)],
                    prepareForCapture: {
                        await PreviewSupport
                            .prewarmOnboardingBackground(for: Locale(identifier: "en_US"))
                    },
                ) {
                    OnboardingLocationAccess(
                        step: .review,
                        isRestoring: true,
                        onContinue: {},
                        onBack: {},
                    )
                    .background(OnboardingBackground())
                    .environment(\.locale, Locale(identifier: "en_US"))
                },
                phaseSnapshot(name: "Regions", phase: .pickRegions),
                phaseSnapshot(
                    name: "RegionsUnavailable",
                    phase: .regionNotice(
                        .init(reason: .readFailed(URLError(.notConnectedToInternet))),
                    ),
                ),
                phaseSnapshot(
                    name: "RegionsChanged",
                    phase: .regionNotice(.init(reason: .historyChanged)),
                ),
                phaseSnapshot(name: "Customize", phase: .customize),
                phaseSnapshot(
                    name: "RecordingOff",
                    phase: .recording,
                    discovery: .ready(RecordingOnboardingRecommendation(
                        isEnabled: false,
                        recentRecordingDevice: nil,
                    )),
                ),
                phaseSnapshot(
                    name: "RecordingElsewhere",
                    phase: .recording,
                    discovery: .ready(RecordingOnboardingRecommendation(
                        isEnabled: false,
                        recentRecordingDevice: RecordingDevice(
                            id: RecordingDeviceID(
                                rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000008")!,
                            ),
                            systemName: "iPhone",
                            nickname: nil,
                            kind: .phone,
                            registeredAt: InstallationRecordingContext.testing
                                .registeredAt,
                            lastSeenAt: InstallationRecordingContext.testing.registeredAt,
                            removedAt: nil,
                            status: .recording,
                            hardwareModelIdentifier: "iPhone16,2",
                        ),
                    )),
                ),
                phaseSnapshot(name: "RecordingLoading", phase: .recording, discovery: .loading),
                phaseSnapshot(
                    name: "RecordingFailure",
                    phase: .recording,
                    discovery: .failed(String(localized: .settingsDevicesLoadFailed)),
                ),
                onboardingSnapshot(
                    name: "PhoneRecordingChoice",
                    configurations: SnapshotConfiguration
                        .combinations(devices: [.iPhoneFullContent]) + [
                            SnapshotConfiguration(
                                dynamicType: .accessibility5,
                                device: .iPhoneFullContent,
                            ),
                        ],
                ) {
                    OnboardingView(
                        gate: LifecycleGateHandle(
                            id: LaunchStepID.onboarding,
                            reason: .userForeground,
                        ),
                        installationContext: unconfirmedPhone,
                        startsAtRecordingChoice: true,
                    )
                    .environment(PreviewSupport.onboardingModel())
                },
                onboardingSnapshot(
                    name: "ConfirmedCustomName",
                    configurations: [SnapshotConfiguration(device: .iPhoneFullContent)],
                ) {
                    OnboardingView(
                        gate: LifecycleGateHandle(
                            id: LaunchStepID.onboarding,
                            reason: .userForeground,
                        ),
                        installationContext: InstallationRecordingContext(
                            currentDevice: .preview,
                            registeredAt: InstallationRecordingContext.testing.registeredAt,
                            recordingChoice: .off,
                            isRejoining: false,
                            initialNickname: "Travel Phone",
                        ),
                        startsAtRecordingChoice: true,
                    )
                    .environment(PreviewSupport.onboardingModel())
                },
                onboardingSnapshot(
                    name: "TabletRecordingChoice",
                    configurations: SnapshotConfiguration.combinations(devices: [.iPadFullContent]),
                ) {
                    OnboardingView(
                        gate: LifecycleGateHandle(
                            id: LaunchStepID.onboarding,
                            reason: .userForeground,
                        ),
                        installationContext: InstallationRecordingContext(
                            currentDevice: CurrentRecordingDevice(
                                id: RecordingDeviceID(
                                    rawValue: UUID(
                                        uuidString: "00000000-0000-0000-0000-000000000003",
                                    )!,
                                ),
                                systemName: "iPad",
                                kind: .tablet,
                                hardwareModelIdentifier: "iPad99,7",
                            ),
                            registeredAt: InstallationRecordingContext.testing.registeredAt,
                            recordingChoice: .unconfirmed,
                            isRejoining: false,
                        ),
                        startsAtRecordingChoice: true,
                    )
                    .environment(PreviewSupport.onboardingModel())
                },
            ]
        }
    }

    extension OnboardingView {
        fileprivate static func welcomeSnapshot(
            name: String,
            configurations: [SnapshotConfiguration],
            locale: Locale = Locale(identifier: "en_US"),
            reduceTransparency: Bool = false,
        ) -> SnapshotCase {
            onboardingSnapshot(
                name: name,
                configurations: configurations,
                locale: locale,
                reduceTransparency: reduceTransparency,
            ) {
                OnboardingView(
                    gate: LifecycleGateHandle(id: LaunchStepID.onboarding, reason: .userForeground),
                    installationContext: .testing,
                )
                .environment(PreviewSupport.onboardingModel())
            }
        }

        private static var unconfirmedPhone: InstallationRecordingContext {
            InstallationRecordingContext(
                currentDevice: .preview,
                registeredAt: InstallationRecordingContext.testing.registeredAt,
                recordingChoice: .unconfirmed,
                isRejoining: false,
            )
        }

        fileprivate static func phaseSnapshot(
            name: String,
            phase: OnboardingFlowModel.Phase,
            page: Int = 0,
            discovery: OnboardingFlowModel.DeviceDiscovery = .idle,
            restoreProgress: OnboardingIntroState.RestoreProgress? = nil,
        ) -> SnapshotCase {
            let configurations: [SnapshotConfiguration] = switch phase {
                case .intro:
                    restoreProgress == nil ? .phoneLightDark :
                        [SnapshotConfiguration(device: .iPhone)]
                case .pickRegions, .customize:
                    .fullContentPhoneLightDark + [
                        SnapshotConfiguration(device: .iPadFullContent),
                        SnapshotConfiguration(
                            dynamicType: .accessibility5,
                            device: .iPhoneFullContent,
                        ),
                    ]
                case .locationAccess:
                    .fullContentPhoneLightDark + [
                        SnapshotConfiguration(
                            dynamicType: .accessibility5,
                            device: .iPhoneFullContent,
                        ),
                    ]
                case .checkingRegions:
                    [SnapshotConfiguration(device: .iPhone)]
                case let .regionNotice(notice):
                    if case .readFailed = notice.reason {
                        [
                            SnapshotConfiguration(device: .iPhoneFullContent),
                            SnapshotConfiguration(
                                dynamicType: .accessibility5,
                                device: .iPhoneFullContent,
                            ),
                        ]
                    } else {
                        [SnapshotConfiguration(device: .iPhoneFullContent)]
                    }
                case .theme, .recording:
                    .fullContentPhoneLightDark
            }
            return onboardingSnapshot(name: name, configurations: configurations) {
                let flow = OnboardingFlowModel(
                    gate: LifecycleGateHandle(id: LaunchStepID.onboarding, reason: .userForeground),
                    installationContext: phase == .recording ? unconfirmedPhone : .testing,
                    startsAtRecordingChoice: false,
                    initialTheme: .standard,
                )
                flow.phase = phase
                flow.page = page
                if let restoreProgress {
                    flow.intro.activity = .restoringBackup(restoreProgress)
                }
                flow.deviceDiscovery = discovery
                if case let .ready(recommendation) = discovery {
                    flow.recordingEnabled = recommendation.isEnabled
                }
                if phase == .customize {
                    let sample = PreviewSupport.primaryRegionDraft()
                    for region in sample.selectedRegions {
                        flow.selection.toggle(region)
                        flow.selection[appearanceFor: region] = sample[appearanceFor: region]
                    }
                }
                return OnboardingView(flow: flow).environment(PreviewSupport.onboardingModel())
            }
        }
    }

    #Preview {
        OnboardingView.snapshotPreviews
    }
#endif

#if DEBUG
    extension OnboardingView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.snapshots(
            OnboardingView.self,
            title: "Onboarding",
            navigationContainer: .none,
        )
    }
#endif
