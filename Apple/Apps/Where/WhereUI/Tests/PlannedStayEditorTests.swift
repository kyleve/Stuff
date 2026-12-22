import AccessibilitySnapshotParser
import SnapshotKit
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct PlannedStayEditorTests {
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
