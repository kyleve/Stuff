import MetalKit
import SwiftUI
import UIKit

struct MetalRoad: UIViewRepresentable {
    let session: DriveSession
    let renderer: Renderer
    let active: Bool
    let failure: (any Error) -> Void

    func makeUIView(context _: Context) -> RoadView {
        RoadView(device: renderer.device, renderer: renderer, session: session, failure: failure)
    }

    func updateUIView(_ view: RoadView, context _: Context) {
        view.update(active: active, screen: session.screen)
    }

    static func dismantleUIView(_ view: RoadView, coordinator _: Void) {
        view.stop()
    }
}

final class RoadView: MTKView, MTKViewDelegate {
    let session: DriveSession
    private let renderer: Renderer
    private let failure: (any Error) -> Void
    private var live = false
    private var firstFrameInFlight = false
    private var resolution = DrivingResolution()
    private var lastSubmitted: (any MTLCommandBuffer)?

    init(
        device: any MTLDevice,
        renderer: Renderer,
        session: DriveSession,
        failure: @escaping (any Error) -> Void,
    ) {
        self.session = session
        self.renderer = renderer
        self.failure = failure
        super.init(frame: .zero, device: device)
        isPaused = true
        isMultipleTouchEnabled = true
        autoResizeDrawable = false
        colorPixelFormat = .bgra8Unorm_srgb
        framebufferOnly = true
        configureCamera()
        delegate = self
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) {
        fatalError("Use init(device:renderer:session:failure:)")
    }

    override var canBecomeFirstResponder: Bool {
        true
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self, name: UIWindow.didBecomeKeyNotification, object: nil)
        center.removeObserver(self, name: UIWindow.didResignKeyNotification, object: nil)
        guard let window else {
            suspend()
            return
        }
        center.addObserver(
            self,
            selector: #selector(becameKey),
            name: UIWindow.didBecomeKeyNotification,
            object: window,
        )
        center.addObserver(
            self,
            selector: #selector(suspend),
            name: UIWindow.didResignKeyNotification,
            object: window,
        )
        becameKey()
    }

    @objc private func becameKey() {
        update(active: live, screen: session.screen)
    }

    @objc private func suspend() {
        pauseRendering()
        session.interrupt()
    }

    private func pauseRendering() {
        isPaused = true
        // The system can deny GPU work as soon as this scene enters the
        // background. Drain submission, without waiting for the GPU to finish.
        lastSubmitted?.waitUntilScheduled()
        lastSubmitted = nil
        resolution = DrivingResolution()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        resizeSurface()
    }

    private func resizeSurface() {
        guard let screen = window?.windowScene?.screen, bounds.width > 0,
              bounds.height > 0 else { return }
        // Keep portrait and wide windows on the same pixel budget. SwiftUI
        // controls remain at the screen's full resolution.
        let scale = min(screen.scale, sqrt(resolution.pixels / (bounds.width * bounds.height)))
        let size = CGSize(
            width: max(1, (bounds.width * scale).rounded()),
            height: max(1, (bounds.height * scale).rounded()),
        )
        if size != drawableSize {
            drawableSize = size
        }
    }

    func update(active: Bool, screen: DriveSession.Screen) {
        live = active
        guard active, let window, window.isKeyWindow || screen == .starting else {
            pauseRendering()
            return
        }
        isPaused = screen == .map || screen == .credits
        if window.isKeyWindow, !isFirstResponder {
            becomeFirstResponder()
        }
    }

    func stop() {
        live = false
        delegate = nil
        suspend()
    }

    func mtkView(_: MTKView, drawableSizeWillChange _: CGSize) {}

    func draw(in _: MTKView) {
        guard live, !firstFrameInFlight, !isPaused else { return }
        let now = CACurrentMediaTime()
        let pixels = resolution.pixels
        resolution.sample(
            at: now,
            moving: session.screen == .driving && abs(session.drive.car.speed) > 0.2,
        )
        if pixels != resolution.pixels {
            resizeSurface()
        }
        guard let drawable = currentDrawable else { return }
        let fps = session.frameRate
        if preferredFramesPerSecond != fps {
            preferredFramesPerSecond = fps
        }
        let output = drawable.texture
        let camera = session.frame(
            at: now,
            date: .now,
            aspect: Float(output.width) / Float(output.height),
        )
        do {
            let command = try renderer.encode(drive: session.drive, view: camera, into: output)
            let first = session.screen == .starting
            firstFrameInFlight = first
            command.addCompletedHandler { [weak self] buffer in
                let error = buffer.error
                guard first || error != nil else { return }
                Task { @MainActor in
                    guard let self, self.delegate != nil else { return }
                    self.firstFrameInFlight = false
                    if let commandError = error as? MTLCommandBufferError,
                       commandError.code == .notPermitted
                    {
                        self.renderer.invalidateAfterInterruption()
                        self.session.interrupt()
                    } else if let error {
                        self.report(error)
                    } else if self.live {
                        self.session.firstFrame()
                    }
                }
            }
            command.present(drawable)
            command.commit()
            lastSubmitted = command
        } catch {
            report(error)
        }
    }

    private func report(_ error: any Error) {
        isPaused = true
        failure(error)
    }
}
