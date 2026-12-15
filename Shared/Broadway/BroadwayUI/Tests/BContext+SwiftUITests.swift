import BroadwayCore
import BroadwayUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct BContextEnvironmentTests {
    private enum ProbeTheme: String, BTheme {
        static let defaultValue: Self = .a
        case a
        case b
    }

    @Test("A SwiftUI-set context takes precedence and reads back synchronously")
    func swiftUISetContextWins() {
        var context = BContext(traits: .system)
        context.themes[ProbeTheme.self] = .b

        var env = EnvironmentValues()
        env.bContext = context

        #expect(env.bContext == context)
        #expect(env.bContext.themes[ProbeTheme.self] == .b)
    }

    @Test("bContext falls back to the default when no SwiftUI context is set")
    func fallsBackToDefault() {
        #expect(EnvironmentValues().bContext == BContextTrait.defaultValue)
    }

    @Test("Transforming bContext (as bTraitOverrides does) round-trips via the SwiftUI value")
    func transformRoundTrips() {
        var env = EnvironmentValues()
        var context = env.bContext
        context.traitOverrides.mode = .dark
        env.bContext = context

        #expect(env.bContext.traits.mode == .dark)
    }

    @Test("SwiftUI resolves a stylesheet on the main actor at mount and after scoped trait changes")
    func stylesheetIsolation() throws {
        let box = StylesheetProbeBox()
        func content(reduceMotion: Bool) -> some View {
            StylesheetProbe(box: box)
                .bTraitOverrides { _, overrides in
                    overrides.accessibility = BAccessibility(isReduceMotionEnabled: reduceMotion)
                }
                .broadwayRoot()
        }
        let host = UIHostingController(rootView: content(reduceMotion: false))
        try show(host) { _ in
            try waitFor { box.reduceMotion == false }
            host.rootView = content(reduceMotion: true)
            try waitFor { box.reduceMotion == true }
            host.rootView = content(reduceMotion: false)
            try waitFor { box.reduceMotion == false }
        }
    }
}

@MainActor
extension EnvironmentValues {
    fileprivate var probeStylesheet: BTooltipStyle {
        // SwiftUI may compute the value before body. Check the executor at the lookup itself.
        MainActor.preconditionIsolated()
        return bContext.stylesheet(BTooltipStyle.self, fallback: .default)
    }
}

@MainActor
private final class StylesheetProbeBox {
    var reduceMotion: Bool?
}

private struct StylesheetProbe: View {
    @Environment(\.probeStylesheet) private var style
    let box: StylesheetProbeBox

    var body: some View {
        Color.clear.onChange(of: style.motion.reduceMotion, initial: true) { _, value in
            box.reduceMotion = value
        }
    }
}

// MARK: - SwiftUI → UIKit mirroring

private enum MirrorTheme: String, BTheme {
    static let defaultValue: Self = .a
    case a
    case b
}

private final class MirrorBox {
    var value: BContext?
}

/// A UIKit view controller (hosted below SwiftUI via a representable) that
/// records the `BContext` it inherits from its trait collection.
private final class CapturingViewController: UIViewController {
    let box: MirrorBox

    init(box: MirrorBox) {
        self.box = box
        super.init(nibName: nil, bundle: nil)
        registerForTraitChanges([BContextTrait.self]) { (vc: CapturingViewController, _) in
            vc.box.value = vc.traitCollection.bContext
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError()
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        box.value = traitCollection.bContext
    }
}

private struct CapturingRepresentable: UIViewControllerRepresentable {
    let box: MirrorBox

    func makeUIViewController(context _: Context) -> CapturingViewController {
        CapturingViewController(box: box)
    }

    func updateUIViewController(_: CapturingViewController, context _: Context) {}
}

@MainActor
struct BContextSwiftUIToUIKitTests {
    @Test("A SwiftUI-set context is mirrored into nested UIKit views")
    func mirrorsToNestedUIKit() throws {
        var context = BContext(traits: .system)
        context.themes[MirrorTheme.self] = .b

        let box = MirrorBox()
        let host = UIHostingController(
            rootView: CapturingRepresentable(box: box).environment(\.bContext, context),
        )

        try show(host) { _ in
            // UIKit picks up the mirrored trait on its own layout/trait pass, so
            // poll rather than assuming it's present on first appearance.
            try waitFor { box.value?.themes[MirrorTheme.self] == .b }
        }
    }
}
