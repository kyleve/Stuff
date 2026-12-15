import SwiftUI

/// The long press supplies both the original location and a cancellation event.
/// Until it recognizes, the scroll view can take a swipe or the calendar can
/// take a pinch. After recognition the same touch drives the whole scrub.
struct CalendarInspectionGesture: UIGestureRecognizerRepresentable {
    enum Kind {
        case tap
        case hold
    }

    let kind: Kind
    let inspection: CalendarInspection
    let enabled: Bool

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(converter: converter, inspection: inspection)
    }

    func makeUIGestureRecognizer(context: Context) -> UIGestureRecognizer {
        let gesture: UIGestureRecognizer
        switch kind {
            case .tap:
                gesture = UITapGestureRecognizer()
            case .hold:
                let hold = UILongPressGestureRecognizer()
                // Seconds before a stationary finger takes control of the calendar.
                hold.minimumPressDuration = 0.25
                gesture = hold
        }
        gesture.delegate = context.coordinator
        gesture.isEnabled = enabled
        return gesture
    }

    func updateUIGestureRecognizer(_ gesture: UIGestureRecognizer, context: Context) {
        context.coordinator.inspection = inspection
        gesture.isEnabled = enabled
    }

    func handleUIGestureRecognizerAction(_ gesture: UIGestureRecognizer, context: Context) {
        let point = context.converter.localLocation
        switch gesture.state {
            case .began:
                if let day = inspection.day(at: point) {
                    inspection.inspect(day, point: point)
                }
            case .changed:
                inspection.drag(to: point)
            case .ended:
                switch kind {
                    case .tap:
                        if let day = inspection.day(at: point) {
                            inspection.inspect(day)
                        }
                    case .hold:
                        inspection.lift()
                }
            case .cancelled, .failed:
                switch kind {
                    case .tap: break
                    case .hold:
                        if inspection.target?.point != nil {
                            inspection.dismiss()
                        }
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
