import AccessibilitySnapshotParser
import SnapshotKit
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct PlannedStayEditorTests {
    @Test(arguments: [false, true])
    func editingTheMountedLastDayKeepsNativeControlsAndTheLinkInSync(
        capturing: Bool,
    ) async throws {
        let model = try await PlanningTestSupport.sharedDayEditor()
        let report = model.report
        let initial = report.forecasts.planning
        let shared = CalendarDay(year: 2026, month: 8, day: 15)
        let moved = shared.adding(days: 2)
        let field = String(localized: .plannedStayEditorBoundaryAccessibility(
            String(localized: .plannedStayEditorLastDay),
            String(localized: .plannedStayEditorExactDate),
        ))
        let stepLabel = String(localized: .plannedStayEditorAdjustDay(field))
        let next = try #require(initial.stays.last)
        let linkLabel = String(localized: .plannedStayEditorNextArrival(next.region.localizedName))
        let root = PlannedStayEditor(model: model)
            .environment(\.isCapturingSnapshot, capturing)
            .whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            // Keep the warning and the departure controls mounted even on short phones.
            host.view.frame.size.height = 1400
            host.view.layoutIfNeeded()
            @MainActor func stepper() -> UIStepper? {
                HostedAccessibility.objects(in: host.view).compactMap { $0 as? UIStepper }
                    .first { $0.accessibilityLabel == stepLabel }
            }
            @MainActor func hasLabel(_ label: String) -> Bool {
                HostedAccessibility.objects(in: host.view)
                    .contains { $0.accessibilityLabel?.contains(label) == true }
            }
            try await waitForHostedState("Exact last day", in: host.view) { stepper() != nil }
            #expect(!hasLabel(linkLabel))
            #expect(model.feedback == nil)
            let control = try #require(stepper())
            control.value += control.stepValue
            control.sendActions(for: .valueChanged)
            #expect(model.feedback?.move?.day == shared.adding(days: 1))
            try await waitForHostedState("California link", in: host.view) { hasLabel(linkLabel) }
            if capturing {
                // Snapshot capture replaces the native picker with a stable date label.
                control.value += control.stepValue
                control.sendActions(for: .valueChanged)
            } else {
                let picker = try #require(AdaptivePaneTestSupport.descendants(
                    of: host.view,
                    matching: UIDatePicker.self,
                )
                .first { CalendarDay(from: $0.date, in: report.calendar) == shared.adding(days: 1)
                })
                picker.date = moved.startOfDay(in: report.calendar)
                picker.sendActions(for: .valueChanged)
            }
            #expect(model.feedback?.move?.day == moved)
            #expect(model.overlaps.travelDays == [moved])
            let duration = WhereFormat.plannedStayDuration(DayBounds(exact: 34))
            try await waitForHostedState("Revised duration", in: host.view) { hasLabel(duration) }
            #expect(stepper() === control)
            let link = try #require(AdaptivePaneTestSupport.descendants(
                of: host.view,
                matching: UISwitch.self,
            ).first { $0.isOn })
            link.setOn(false, animated: false)
            link.sendActions(for: .valueChanged)
            try await waitForHostedState("Unlinked overlap", in: host.view) {
                hasLabel(String(localized: .plannedStaysDefiniteOverlap)) && hasLabel(linkLabel)
            }
            #expect(model.feedback == nil)
            #expect(model.overlaps.travelDays.isEmpty)
            link.setOn(true, animated: false)
            link.sendActions(for: .valueChanged)
            #expect(model.feedback?.move?.neighbor == next.id)
            try await waitForAsync { model.feedback == nil }
            #expect(model.overlaps.travelDays == [moved])
        }
        #expect(try await report.services.plannedStays.snapshot() == initial)
    }

    @Test func tappingDeletePresentsConfirmationBeforeWriting() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        let stay = try PlanningTestSupport.stay(
            region: .california,
            from: PlanningTestSupport.today,
            through: PlanningTestSupport.today.adding(days: 5),
        )
        try await report.forecasts.create(stay: stay)
        let model = PlannedStayEditorModel(report: report, mode: .edit(stay))
        var dismissed = false
        let root = Form {
            DeletePlannedStayButton(model: model) { dismissed = true }
        }.whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            let presenter = try #require(host.view.window?.rootViewController)
            defer { presenter.dismiss(animated: false) }
            let delete = String(localized: .plannedStayEditorDelete)
            try await activateHostedButton(delete, in: host.view) { $0 == delete }
            try await waitForAsync {
                guard let dialog = presenter.presentedViewController as? UIAlertController else {
                    return false
                }
                return !dialog.isBeingPresented && dialog.transitionCoordinator == nil
            }
            let confirmation = try #require(presenter.presentedViewController as? UIAlertController)
            #expect(confirmation.actions
                .contains { $0.style == .destructive && $0.title == delete })
            #expect(confirmation.actions.contains { $0.style == .cancel })
            #expect(!dismissed)
            #expect(try await report.services.plannedStays.snapshot().stays == [stay])
        }
    }

    @Test(arguments: [false, true])
    func resizingDuringSavePreservesOneWriteAndItsResult(fails: Bool) async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        await report.refresh()
        let model = PlannedStayEditorModel(report: report, mode: .new(initialRegion: .california))
        let state = AdaptivePaneHostState()
        var mounts = 0
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            PlannedStayEditorDestination {
                mounts += 1
                return model
            }
        })
        host.safeAreaRegions = []
        let gate = TestStore.OperationGate()
        await store.gateNextPlannedStayWrite(with: gate)
        if fails {
            await store.failPlannedStays()
        }
        try await show(host) { controller in
            try await waitForAsync { mounts == 1 }
            let saving = Task { await model.save(model.preview) }
            await gate.waitUntilReached()
            do {
                for pose in [
                    SnapshotConfiguration.DuoPose.outerPortrait,
                    .innerPortrait,
                    .tabletop,
                    .outerPortrait,
                ] {
                    try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                    #expect(model.isSaving)
                    #expect(mounts == 1)
                    #expect(model.region == .california)
                    #expect(await store.plannedStayWriteCount == 1)
                }
                #expect(await model.save(model.preview) == false)
                #expect(await store.plannedStayWriteCount == 1)
                await gate.release()
                #expect(await saving.value == !fails)
                #expect(!model.isSaving)
                if fails {
                    guard case let .failed(error) = model.saveState else {
                        Issue.record("The failed save must remain visible after resizing")
                        return
                    }
                    #expect(error is PlannedStaySaveFailure)
                }
                let snapshot = try await report.services.plannedStays.snapshot()
                #expect(snapshot.stays.count == (fails ? 0 : 1))
            } catch {
                await gate.release()
                _ = await saving.value
                throw error
            }
        }
    }
}
