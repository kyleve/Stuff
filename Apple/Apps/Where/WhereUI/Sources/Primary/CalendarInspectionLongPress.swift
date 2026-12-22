import SwiftUI

/// A stationary hold must show the day before the finger moves. SwiftUI's
/// press-then-drag sequence can recognize the press without a drag location.
/// The recognizer also lets us reject a hold outside the grid before it takes
/// over scrolling, and distinguish a cancelled press from a lift.
struct CalendarInspectionLongPress: UIGestureRecognizerRepresentable {
    let inspection: CalendarInspection
    let enabled: Bool

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(converter: converter, inspection: inspection)
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let gesture = UILongPressGestureRecognizer()
        // Seconds before a stationary finger takes control of the calendar.
        gesture.minimumPressDuration = 0.25
        gesture.delegate = context.coordinator
        gesture.isEnabled = enabled
        return gesture
    }

    func updateUIGestureRecognizer(_ gesture: UILongPressGestureRecognizer, context: Context) {
        context.coordinator.inspection = inspection
        gesture.isEnabled = enabled
    }

    func handleUIGestureRecognizerAction(
        _ gesture: UILongPressGestureRecognizer,
        context: Context,
    ) {
        switch gesture.state {
            case .began:
                let point = context.converter.localLocation
                if let day = inspection.day(at: point) {
                    inspection.inspect(day, point: point)
                }
            case .changed:
                inspection.drag(to: context.converter.localLocation)
            case .ended:
                inspection.lift()
            case .cancelled, .failed:
                if inspection.target?.point != nil {
                    inspection.dismiss()
                }
            case .possible: break
            @unknown default: break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let converter: CoordinateSpaceConverter
        var inspection: CalendarInspection

        init(converter: CoordinateSpaceConverter, inspection: CalendarInspection) {
            self.converter = converter
            self.inspection = inspection
        }

        func gestureRecognizerShouldBegin(_: UIGestureRecognizer) -> Bool {
            // Ignore the estimate's controls, grid padding and empty slots.
            inspection.day(at: converter.localLocation) != nil
        }
    }
}
