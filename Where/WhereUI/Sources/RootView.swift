import InstallerKit
import LifecycleKit
import LifecycleKitUI
import PeriscopeUI
import SnapshotKit
import SwiftUI
@_spi(Testing) import WhereCore
#if DEBUG
    import Inspector
    import PeriscopeCore
    import PeriscopeTools
#endif

/// The app's root: the launch plan gated in front of `MainTabs`, the Liquid
/// Glass tab bar for Locations, optional Elsewhere, Your Year, and Settings.
///
/// `LifecycleContainer` renders the splash / onboarding UI while the
/// `LifecycleRunner` runs, then the `TabView` (the real "logged-in" UI — the
/// launch *destination*, not a step) once it reaches `.ready`, built from the
/// session the launch's trunk produced. The first visible ready reveal is
/// always covered by the splash minimum, including after a headless launch
/// whose foreground drive coalesces between renders. The model is built at
/// launch (so CoreLocation is wired for background relaunch) and shared down
/// through the environment.
public struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: WhereModel
    #if DEBUG
        /// The logged-in tab bar's measured edge insets, reported up from `MainTabs` and
        /// handed to the sibling `DeveloperOverlay` so its button rests clear of the
        /// tab bar. Zero when logged out (no tab bar in the tree).
        @State private var developerTabBarInset = EdgeInsets()
        /// The footprint the non-modal floating developer HUD occupies, reported up
        /// from the sibling `DeveloperOverlay` and applied as extra safe area to the
        /// app content so screens behind the HUD can scroll clear of it.
        @State private var developerOverlayInsets = EdgeInsets()
        /// Periscope's "log view mode" mirror, built once the launch bootstrap has
        /// opened the log store. Injected into the environment so
        /// `debugLogInspectable(_:)` badges across the app can reveal their scopes;
        /// the developer overlay binds its toggle to it.
        @State private var inspector: PeriscopeInspector?
        /// Watches the shared pipeline for `.warning`+ records and shows them as
        /// in-app toasts while developing. Retained for the process; started once
        /// the store is available.
        @State private var alerter: PeriscopeAlerter?
        @State private var toastCenter = DeveloperToastCenter()
        /// One process-scoped designer draft. Its configuration persists, but
        /// applying it to real cards remains session-only.
        @State private var cardDesigner = CardDesignerModel(
            store: .standard,
            key: "where.debug.card-designer.configuration",
        )
    #endif
    private let updates: UpdateModel?
    private let launcher: LifecycleRunner<WhereSession>
    private let primaryAppIconName: String
    #if DEBUG
        private let developerLaunchController: WhereDeveloperLaunchController?
        /// Hosted snapshots have no active SwiftUI scene even though their
        /// controller is on screen. Production leaves this nil and follows the
        /// real scene phase; the testing SPI can explicitly model visibility.
        private let presentationVisibilityOverride: Bool?
    #endif

    // Inject the app-owned model + runner built at launch. The app uses this.
    #if DEBUG
        public init(
            model: WhereModel,
            launcher: LifecycleRunner<WhereSession>,
            primaryAppIconName: String,
            updates: UpdateModel? = nil,
            developerLaunchController: WhereDeveloperLaunchController? = nil,
        ) {
            _model = State(initialValue: model)
            self.launcher = launcher
            self.primaryAppIconName = primaryAppIconName
            self.updates = updates
            self.developerLaunchController = developerLaunchController
            presentationVisibilityOverride = nil
        }

        @_spi(Testing)
        public init(
            model: WhereModel,
            launcher: LifecycleRunner<WhereSession>,
            primaryAppIconName: String,
            updates: UpdateModel? = nil,
            presentationVisibilityOverride: Bool,
        ) {
            _model = State(initialValue: model)
            self.launcher = launcher
            self.primaryAppIconName = primaryAppIconName
            self.updates = updates
            developerLaunchController = nil
            self.presentationVisibilityOverride = presentationVisibilityOverride
        }
    #else
        public init(
            model: WhereModel,
            launcher: LifecycleRunner<WhereSession>,
            primaryAppIconName: String,
            updates: UpdateModel? = nil,
        ) {
            _model = State(initialValue: model)
            self.launcher = launcher
            self.primaryAppIconName = primaryAppIconName
            self.updates = updates
        }
    #endif

    public var body: some View {
        RootStyledContent { stylesheet in
            ZStack {
                Group {
                    switch launchPresentation {
                        case .sessionLaunch:
                            WhereSessionLaunch(
                                model: model,
                                launcher: launcher,
                                style: stylesheet.launch,
                                isPresentationVisible: isLifecyclePresentationVisible,
                            )
                        case let .blocked(failure):
                            DataCompatibilityView(failure: failure) {
                                await model.compatibility.refresh(model: model)
                            }
                        case .retiring:
                            LaunchSplashView()
                    }
                }
                // Extend the app content's safe area by the floating HUD's footprint so
                // scroll views behind the non-modal window inset and their last rows
                // clear it. Scoped to the content only — never the sibling overlay/toast
                // layers below — so the overlay's own geometry can't feed back on itself.
                #if DEBUG
                .safeAreaPadding(developerOverlayInsets)
                #endif

                // The floating developer launcher/accordion sits above every launch
                // phase and tab so its tools are reachable from anywhere (even logged
                // out). Selected tools open in its HUD. The whole surface is DEBUG-only
                // and compiled out of release entirely.
                #if DEBUG
                    DeveloperOverlay(tabBarInset: developerTabBarInset)
                    // High-severity log toasts float above everything, including the
                    // developer overlay, so a warning/error is visible wherever it fires.
                    DeveloperToastOverlay(center: toastCenter)
                #endif
            }
            #if DEBUG
            .onPreferenceChange(DeveloperTabBarInsetKey.self) { developerTabBarInset = $0 }
            .onPreferenceChange(DeveloperOverlayInsetKey.self) { developerOverlayInsets = $0 }
            .task { configureDeveloperLogging() }
            .onChange(of: model.logStore.map(ObjectIdentifier.init)) { _, _ in
                configureDeveloperLogging()
            }
            #endif
            // Seed the app's root logging context so any view that logs freeform via
            // `\.logContext` emits under the "Where" scope rather than a bare root.
            .logContext(WhereLog.root)
            .environment(\.primaryAppIconName, primaryAppIconName)
        }
        .whereEnvironment(environment)
    }

    private enum LaunchPresentation {
        case sessionLaunch
        case blocked(DataCompatibilityFailure)
        case retiring
    }

    private var launchPresentation: LaunchPresentation {
        guard model.compatibility.isBlocking(model) else { return .sessionLaunch }
        switch model.compatibility.coordinator.state {
            case .checking:
                // The launch gate already prevents opening history. Keeping the container mounted
                // lets the pulse and slow-launch caption continue when verification succeeds.
                return .sessionLaunch
            case let .blocked(failure):
                return .blocked(failure)
            case .allowed, .offline:
                // Access can recover before the old account's session finishes shutting down.
                return .retiring
        }
    }

    private var environment: WhereEnvironment {
        #if DEBUG
            .app(.init(
                model: model,
                updates: updates,
                developer: .init(
                    inspector: inspector,
                    launchController: developerLaunchController,
                    cardDesigner: cardDesigner,
                ),
            ))
        #else
            .app(.init(model: model, updates: updates))
        #endif
    }

    private var isLifecyclePresentationVisible: Bool {
        #if DEBUG
            presentationVisibilityOverride ?? (scenePhase == .active)
        #else
            scenePhase == .active
        #endif
    }

    #if DEBUG
        /// Build the log-view-mode inspector and start the toast alerter once the
        /// launch bootstrap has opened the process-global store. Idempotent: it's
        /// driven from both the initial `.task` (fixtures that inject a store up
        /// front) and an `.onChange` (the app, where the store opens off the
        /// launch path), and does nothing until the store exists or after it's
        /// wired once.
        private func configureDeveloperLogging() {
            guard inspector == nil, let store = model.logStore else { return }
            inspector = PeriscopeInspector(system: .shared, store: store)
            let alerter = PeriscopeAlerter(
                system: .shared,
                threshold: .warning,
                handler: DeveloperToastAlertHandler(center: toastCenter),
            )
            alerter.start()
            self.alerter = alerter
        }
    #endif
}

#if DEBUG
    extension RootView: SnapshotProviding {
        /// The logged-in root is multi-phase async work — splash → launch steps →
        /// `.ready` → `MainTabs` activation → glass-material adaptation — and
        /// every phase is pixel-quiet under capture (motion frozen, animations
        /// disabled), so pixel stability alone can bake *any* intermediate phase
        /// on a slow runner (CI captured the splash and the pre-activation tabs).
        ///
        /// The pre-capture hook awaits the launcher's drive — `run()` is
        /// idempotent and awaits the in-flight drive, a deterministic "reached
        /// `.ready`" signal — so the raised settle floor only has to outlast the
        /// post-ready tail: `MainTabs`' `.task` activation (empty-store re-pull +
        /// Resolve badge) and the native glass toolbar/tab bar material
        /// adaptation, which starts quiet a few hundred ms after the chrome
        /// hosts. Those have no reachable completion signal (the scene's report
        /// model is private to `MainTabs`; the adaptation has no public
        /// notification), hence the generous floor — see the flakiness ledger in
        /// [STU-280](https://linear.app/kve/issue/STU-280).
        public static var snapshots: [SnapshotCase] {
            let model = welcomeDisabled(PreviewSupport.loadedModel())
            let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: .userForeground)
            let recordingWarningModel = welcomeDisabled(
                PreviewSupport.recordingConfigurationWarningAppModel(),
            )
            let recordingWarningLauncher = WhereLaunch.makeLauncherForTesting(
                model: recordingWarningModel,
                reason: .userForeground,
            )
            whereSnapshot(
                name: "LoggedIn",
                configurations: .fullContentPhoneLightDark,
                settle: .settledAtLeast(minDuration: 1.5),
                onReadyToSnapshot: { await launcher.run() },
            ) {
                RootView(
                    model: model,
                    launcher: launcher,
                    primaryAppIconName: "AppIcon",
                    presentationVisibilityOverride: true,
                )
                .task { await launcher.run() }
            }
            whereSnapshot(
                name: "RecordingConfigurationWarning",
                configurations: .fullContentPhoneLightDark,
                settle: .settledAtLeast(minDuration: 1.5),
                onReadyToSnapshot: { await recordingWarningLauncher.run() },
            ) {
                RootView(
                    model: recordingWarningModel,
                    launcher: recordingWarningLauncher,
                    primaryAppIconName: "AppIcon",
                    presentationVisibilityOverride: true,
                )
                .task { await recordingWarningLauncher.run() }
            }
        }

        private static func welcomeDisabled(_ model: WhereModel) -> WhereModel {
            model.preferences.regionWelcomeScope = .none
            return model
        }
    }

    // The from-scratch launch preview (splash → onboarding) — the matrix pins
    // only the logged-in root, so this stays as a bespoke preview alongside the
    // cutsheet.
    #Preview {
        let model = PreviewSupport.onboardingModel()
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: .userForeground)
        RootView(
            model: model,
            launcher: launcher,
            primaryAppIconName: "AppIcon",
        )
        .task { await launcher.run() }
    }

    #Preview("Logged in") {
        RootView.snapshotPreviews
    }
#endif

/// Resolves launch appearance beneath the root that owns its Broadway context.
private struct RootStyledContent<Content: View>: View {
    @Environment(\.stylesheet) private var stylesheet
    @ViewBuilder let content: (WhereStylesheet) -> Content

    var body: some View {
        content(stylesheet)
    }
}
