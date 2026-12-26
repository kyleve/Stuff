import UIKit

extension RoadView {
    func configureCamera() {
        let drag = UIPanGestureRecognizer(target: self, action: #selector(orbit))
        drag.maximumNumberOfTouches = 1
        addGestureRecognizer(drag)
        addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(magnify)))
        let scroll = UIPanGestureRecognizer(target: self, action: #selector(wheel))
        scroll.allowedScrollTypesMask = .all
        scroll.allowedTouchTypes = []
        addGestureRecognizer(scroll)
    }

    @objc private func orbit(_ drag: UIPanGestureRecognizer) {
        if drag.state == .began || drag.state == .changed {
            let delta = drag.translation(in: self)
            session.pan(delta: SIMD2(Float(delta.x), Float(delta.y)))
            drag.setTranslation(.zero, in: self)
        } else {
            session.endPan()
        }
    }

    @objc private func magnify(_ pinch: UIPinchGestureRecognizer) {
        session.zoom(by: Float(pinch.scale))
        pinch.scale = 1
    }

    @objc private func wheel(_ scroll: UIPanGestureRecognizer) {
        let distance = scroll.translation(in: self).y
        session.zoom(by: exp(Float(distance) * 0.004))
        scroll.setTranslation(.zero, in: self)
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        let other = presses.filter { press in
            guard let key = press.key, key.modifierFlags.intersection([
                .command,
                .control,
                .alternate,
            ]).isEmpty else { return true }
            return !session.press(key.keyCode, date: .now)
        }
        if !other.isEmpty {
            super.pressesBegan(other, with: event)
        }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        let other = presses.filter { press in
            guard let key = press.key else { return true }
            return !session.release(key.keyCode)
        }
        if !other.isEmpty {
            super.pressesEnded(other, with: event)
        }
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        let other = presses.filter { press in
            guard let key = press.key else { return true }
            return !session.release(key.keyCode)
        }
        if !other.isEmpty {
            super.pressesCancelled(other, with: event)
        }
    }
}
