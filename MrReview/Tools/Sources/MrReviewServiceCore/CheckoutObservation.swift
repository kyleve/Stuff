import CoreServices
import Foundation
import ServiceLifecycle

/// Notifications can be coalesced, dropped or arrive before an atomic save
/// finishes. Treat all paths as untrusted and rescan through PlanLibrary.
private final class Wakeup: Sendable {
    let continuation: AsyncStream<Void>.Continuation

    init(_ continuation: AsyncStream<Void>.Continuation) {
        self.continuation = continuation
    }
}

private func watch(_ directory: URL, wakeup: Wakeup) -> FSEventStreamRef? {
    var context = FSEventStreamContext(
        version: 0,
        info: Unmanaged.passUnretained(wakeup).toOpaque(),
        retain: { pointer in
            guard let pointer else { return nil }
            _ = Unmanaged<Wakeup>.fromOpaque(pointer).retain()
            return pointer
        },
        release: { pointer in
            if let pointer {
                Unmanaged<Wakeup>.fromOpaque(pointer).release()
            }
        },
        copyDescription: nil,
    )
    guard let stream = FSEventStreamCreate(
        nil,
        { _, context, _, _, _, _ in
            guard let context else { return }
            Unmanaged<Wakeup>.fromOpaque(context).takeUnretainedValue().continuation.yield()
        },
        &context,
        [directory.path] as CFArray,
        FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
        0.35,
        FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer),
    ) else { return nil }
    FSEventStreamSetDispatchQueue(stream, DispatchQueue(label: "com.stuff.mrreview.observation"))
    guard FSEventStreamStart(stream) else {
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        return nil
    }
    return stream
}

struct CheckoutObservation: Service {
    let library: Library
    let checkout: URL

    func run() async throws {
        await cancelWhenGracefulShutdown {
            let (hints, continuation) = AsyncStream<Void>
                .makeStream(bufferingPolicy: .bufferingNewest(1))
            let wakeup = Wakeup(continuation)
            let events = withExtendedLifetime(wakeup) {
                watch(checkout.appending(path: "Plans"), wakeup: wakeup)
            }
            if events == nil {
                library.diagnostics.record(.observationUnavailable, .zero)
            }
            defer {
                if let events {
                    FSEventStreamStop(events)
                    FSEventStreamInvalidate(events)
                    FSEventStreamRelease(events)
                }
            }
            let timer = DispatchSource.makeTimerSource()
            timer.schedule(deadline: .now(), repeating: events == nil ? 5 : 30)
            timer.setEventHandler { continuation.yield() }
            timer.activate()
            defer { timer.cancel() }
            for await _ in hints {
                do { try await library.reconcilePlans() }
                catch { library.diagnostics.record(.scanFailed, .zero) }
                if await library.isStopped {
                    break
                }
            }
        }
        await library.shutdown()
    }
}
