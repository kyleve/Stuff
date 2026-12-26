import BroadwayCore
@testable import BroadwayUI
import Observation
import SwiftUI
import TestHostSupport
import Testing

@MainActor
@Suite(.serialized)
struct BTooltipTests {
    @Test func sharedStyleFollowsAccessibilityTraits() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.accessibility = BAccessibility()
        let regular = try context.stylesheets.get(BTooltipStyle.self)
        #expect(regular == .default)
        #expect(regular.motion.hiddenScale < 1)

        context.traitOverrides.accessibility = BAccessibility(
            isDarkerSystemColorsEnabled: true,
            isReduceMotionEnabled: true,
        )
        let accessible = try context.stylesheets.get(BTooltipStyle.self)
        #expect(regular.geometry == accessible.geometry)
        #expect(regular.surface.outlineWidth < accessible.surface.outlineWidth)
        #expect(accessible.motion.hiddenScale == 1)
        #expect(accessible.motion.transition == accessible.motion.fade)
    }

    @Test func clippedTargetControlsTheTipButDoesNotConfineTheCard() throws {
        let host = CGRect(x: 0, y: 0, width: 340, height: 650)
        let viewport = CGRect(x: 0, y: 300, width: 340, height: 180)
        let target = CGRect(x: 61, y: 180, width: 60, height: 150)
        let style = BTooltipStyle.default.geometry
        let plan = try #require(BTooltipPlacement(
            target: target.intersection(viewport),
            point: nil,
            bounds: host,
            style: style,
        )).layout(for: 132)
        #expect(plan.above)
        #expect(plan.frame.maxY + style.tipHeight + style.gap == viewport.minY)
        #expect(plan.frame.minX + plan.tipX == target.midX)
        #expect(host.contains(plan.frame))
        #expect(BTooltipPlacement(
            target: target.offsetBy(dx: 0, dy: -31).intersection(viewport),
            point: nil,
            bounds: host,
            style: style,
        ) == nil)
    }

    @Test func leadingEdgeAndTallTargetsRespectTheChosenPane() throws {
        let pane = CGRect(x: 420, y: 0, width: 300, height: 400)
        let style = BTooltipStyle.default.geometry
        let top = try #require(BTooltipPlacement(
            target: CGRect(x: 422, y: 5, width: 50, height: 40),
            point: nil,
            bounds: pane,
            style: style,
        )).layout(for: 170)
        #expect(!top.above)
        #expect(pane.contains(top.frame))
        #expect(top.frame.minX + top.tipX == 447)
        let sliver = try #require(BTooltipPlacement(
            target: CGRect(x: 715, y: 250, width: 50, height: 30),
            point: nil,
            bounds: pane,
            style: style,
        )).layout(for: 80)
        #expect(sliver.frame.minX + sliver.tipX == 717.5)
        let large = try #require(BTooltipPlacement(
            target: pane,
            point: CGPoint(x: 580, y: 295),
            bounds: pane,
            style: style,
        )).layout(for: 700)
        #expect(large.above)
        #expect(pane.contains(large.frame))
        #expect(large.frame.maxY < 295)
    }

    @Test func shortCardFitsAboveEvenWhenThereIsMoreRoomBelow() throws {
        let pane = CGRect(x: 0, y: 0, width: 300, height: 400)
        let placement = try #require(BTooltipPlacement(
            target: CGRect(x: 100, y: 110, width: 40, height: 40),
            point: nil,
            bounds: pane,
            style: BTooltipStyle.default.geometry,
        ))
        let long = placement.layout(for: 700)
        #expect(!long.above)
        #expect(long.frame.size == placement.limit)
        #expect(pane.contains(long.frame))
        let short = placement.layout(for: 40)
        #expect(short.above)
        #expect(short.frame.height == 40)
        #expect(short.tipX == long.tipX)
    }

    @Test func visibleTargetDismissesWhenThePaneHasNoRoomForACard() async throws {
        let model = TooltipFixture()
        let root = TooltipSourceProbe(model: model)
            .frame(width: 260, height: 400)
            .tooltipContainer { proxy, point in
                let height: CGFloat = model.restrictPane ? 20 : proxy.size.height
                return CGRect(
                    x: 0,
                    y: point.y - height / 2,
                    width: proxy.size.width,
                    height: height,
                )
            }
        try await show(UIHostingController(rootView: root)) { _ in
            model.target = .init(selection: 1)
            try await waitForAsync { model.presented }
            model.restrictPane = true
            try await waitForAsync { model.target == nil && model.button?.window == nil }
        }
    }

    @Test func nestedHostsOwnIndependentSelectionsAndOldSourcesCannotDismissTheirSuccessor(
    ) async throws {
        let first = TooltipFixture()
        let second = TooltipFixture()
        let nested = TooltipFixture()
        let unhosted = TooltipFixture()
        let root = VStack {
            VStack {
                TooltipSourceProbe(model: first)
                TooltipSourceProbe(model: second)
                TooltipSourceProbe(model: nested)
                    .frame(maxWidth: .infinity, minHeight: 240)
                    .tooltipContainer()
            }
            .tooltipContainer()
            TooltipSourceProbe(model: unhosted)
        }
        try await show(UIHostingController(rootView: root)) { _ in
            unhosted.target = .init(selection: 0)
            first.target = .init(selection: 1)
            nested.target = .init(selection: 2)
            try await waitForAsync { first.presented && nested.presented }
            #expect(unhosted.button == nil)
            second.target = .init(selection: 3)
            try await waitForAsync { first.target == nil && second.presented }
            first.mounted = false
            try await waitForAsync { first.button?.window == nil }
            #expect(second.target?.selection == 3)
            #expect(nested.target?.selection == 2)

            second.target = .init(selection: 4)
            try await waitForAsync { second.button?.currentTitle == "4" }
            // Removing the source must also clear a change SwiftUI hasn't rendered.
            second.target = .init(selection: 5)
            second.mounted = false
            try await waitForAsync { second.button?.window == nil }
            #expect(second.target == nil)
            #expect(nested.target?.selection == 2)
        }
    }

    @Test func simultaneousSelectionsReleaseTheOtherBindingForReuse() async throws {
        let first = TooltipFixture()
        let second = TooltipFixture()
        let root = VStack {
            TooltipSourceProbe(model: first)
            TooltipSourceProbe(model: second)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .tooltipContainer()
        try await show(UIHostingController(rootView: root)) { _ in
            first.target = .init(selection: 1)
            second.target = .init(selection: 1)
            try await waitForAsync { first.presented || second.presented }
            let (active, other) = first.presented ? (first, second) : (second, first)
            try #require(other.target == nil)

            // Reuse the same value immediately, before another frame is guaranteed.
            other.target = .init(selection: 1)
            try await waitForAsync { active.target == nil && other.presented }
            #expect(other.target?.selection == 1)
        }
    }

    @Test func displacementClearsTheCurrentBindingEvenWhenTheSelectionIsEqual() async throws {
        let original = TooltipFixture()
        let replacement = TooltipFixture()
        let other = TooltipFixture()
        let root = VStack {
            SwappableTooltipSource(original: original, replacement: replacement)
            TooltipSourceProbe(model: other)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .tooltipContainer()
        try await show(UIHostingController(rootView: root)) { _ in
            original.target = .init(selection: 1)
            replacement.target = .init(selection: 1)
            try await waitForAsync { original.presented }
            original.mounted = false
            try await waitForAsync { replacement.presented }
            other.target = .init(selection: 2)
            try await waitForAsync { other.presented && replacement.target == nil }
            #expect(original.target?.selection == 1)
        }
    }

    @Test func buttonOutsideScrollClipTracksSelectionThroughNavigationAndTabs() async throws {
        let model = TooltipFixture()
        let host = UIHostingController(rootView: TooltipHarness(model: model))
        try await show(host) { controller in
            try await waitForAsync { !model.source.isEmpty }
            model.select(1, x: 40)
            try await waitForAsync { model.button?.currentTitle == "1" }
            let button = try #require(model.button)
            try await waitForAsync {
                model.presented && button.convert(button.bounds, to: controller.view).height >= 79
            }
            let first = button.convert(button.bounds, to: controller.view)
            #expect(
                first.maxY < model.source.minY,
                "Button \(first) with scroll source \(model.source)",
            )
            model.select(2, x: 180)
            try await waitForAsync { model.button?.currentTitle == "2" }
            try await waitForAsync {
                let rect = button.convert(button.bounds, to: controller.view)
                return controller.view
                    .hitTest(CGPoint(x: rect.midX, y: rect.midY), with: nil) === button
            }
            button.sendActions(for: .touchUpInside)
            #expect(model.actions == [2])
            // Retarget without moving the anchor. The action must change too.
            model.select(3, x: 180)
            try await waitForAsync { model.button?.currentTitle == "3" }
            button.sendActions(for: .touchUpInside)
            #expect(model.actions == [2, 3])
            model.target?.viewport.origin.y = 36
            try await waitForAsync { model.target == nil && model.button?.window == nil }
        }
    }
}

@Observable @MainActor private final class TooltipFixture {
    var source = CGRect.zero
    var target: BTooltipTarget<Int>?
    var mounted = true
    var restrictPane = false
    var presented = false
    weak var button: UIButton?
    var actions: [Int] = []

    func select(_ value: Int, x: CGFloat) {
        target = BTooltipTarget(
            selection: value,
            rect: CGRect(x: x, y: 4, width: 32, height: 30),
            viewport: CGRect(x: 0, y: 0, width: source.width, height: 40),
        )
    }
}

private struct SwappableTooltipSource: View {
    let original: TooltipFixture
    let replacement: TooltipFixture

    var body: some View {
        @Bindable var owner = original.mounted ? original : replacement
        Color.blue.frame(width: 80, height: 50)
            .tooltip(target: $owner.target) { value in
                TooltipProbe(model: owner, selection: value).frame(height: 40)
            }
    }
}

private struct TooltipSourceProbe: View {
    @Bindable var model: TooltipFixture
    var body: some View {
        if model.mounted {
            Color.orange.frame(width: 80, height: 50)
                .tooltip(target: $model.target) { value in
                    TooltipProbe(model: model, selection: value).frame(height: 40)
                }
        }
    }
}

private struct TooltipHarness: View {
    @Bindable var model: TooltipFixture

    var body: some View {
        TabView {
            Tab {
                NavigationStack {
                    ScrollView {
                        Color.blue.frame(width: 255, height: 60)
                            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) {
                                model.source = $0
                            }
                            .tooltip(target: $model.target) { value in
                                TooltipProbe(model: model, selection: value).frame(height: 80)
                            }
                    }
                    .frame(width: 260, height: 40)
                }
            } label: { Text("Example") }
        }
        .tooltipContainer()
    }
}

private struct TooltipProbe: UIViewRepresentable {
    let model: TooltipFixture
    let selection: Int
    func makeUIView(context _: Context) -> UIButton {
        let button = UIButton(type: .system)
        model.button = button
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        model.presented = context.environment.isTooltipPresented
        button.setTitle(String(selection), for: .normal)
        button.removeTarget(nil, action: nil, for: .touchUpInside)
        button.addAction(UIAction { _ in model.actions.append(selection) }, for: .touchUpInside)
    }
}
