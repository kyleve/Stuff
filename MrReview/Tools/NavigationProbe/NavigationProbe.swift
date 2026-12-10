import Darwin
import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import UIKit

/// This executable lives only in the temporary probe bundle. Its in-memory
/// library, bundle identity and scene are separate from the installed app.
@main
struct NavigationProbe: App {
    private let fixture: CachedReview
    private let reader: PullReader
    private let columns = ReviewColumns()
    private let heartbeat = Heartbeat()

    init() {
        let arguments = CommandLine.arguments.dropFirst().compactMap(Int.init)
        guard arguments.count == 2, arguments[0] >= 64, arguments[1] >= 1 else {
            fatalError("Run the probe through run.py with a file and line count")
        }
        do {
            fixture = try CachedReview(count: arguments[0], linesPerFile: arguments[1])
        } catch {
            fatalError("Could not create the isolated library: \(error)")
        }
        reader = PullReader(fixture.review)
        columns.resized(1200)
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                CachedFeed(reader: reader, fixture: fixture)
                    .environment(\.reviewColumns, columns)
            }
            .reviewRoot()
            .frame(minWidth: 1120, minHeight: 650)
            .task { await run() }
        }
        .commands { ReviewCommands(updates: EmptyView()) }
    }

    private func run() async {
        let monitor = Task { await heartbeat.monitor() }
        defer { monitor.cancel() }
        let files = fixture.review.diff.files
        do {
            try await wait("opening the diff") {
                columns.pinned && reader.top != nil && reader.patches[files[0].id] != nil
            }
            heartbeat.report("Open review")

            for index in [5, files.count - 30, 20, files.count - 30] {
                let file = files[index]
                // The list delegate can select the row without activating
                // its SwiftUI button. Issue that action once when needed.
                print("Selecting \(file.path)")
                let navigation = reader.navigationID
                try await selectNativeRow(index, fileCount: files.count)
                if reader.navigationID == navigation {
                    print("Selected the native row and invoked its jump programmatically.")
                    reader.go(reader.destination(file.id))
                }
                try await wait("reaching \(file.path)") {
                    reader.scroll == nil && reader.top?.file == file.id && reader
                        .patches[file.id] != nil
                }
                heartbeat.report("Jump to \(file.path)")
                // Keep the measurement alive while neighboring patches arrive.
                // A header can be visible a frame before a long layout pass.
                try await Task.sleep(for: .seconds(1))
                guard reader.top?.file == file.id
                else {
                    throw Failure(
                        "Drifted away from \(file.path) to \(String(describing: reader.top))",
                    )
                }
                heartbeat.report("After arrival")
            }
            guard heartbeat.longest < .seconds(2) else {
                throw Failure("Main thread stopped responding for \(heartbeat.longest)")
            }
            print("PASS. All files reached and no main-thread stall of two seconds or longer.")
            exit(EXIT_SUCCESS)
        } catch {
            print("FAIL. \(error)")
            exit(EXIT_FAILURE)
        }
    }

    private func wait(_ action: String, until ready: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(20))
        while !ready() {
            guard ContinuousClock.now < deadline else { throw Failure("Timed out \(action)") }
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    private func selectNativeRow(_ index: Int, fileCount: Int) async throws {
        func section(in view: UIView) -> (UICollectionView, Int)? {
            if let list = view as? UICollectionView,
               let section = (0 ..< list.numberOfSections)
                   .first(where: { list.numberOfItems(inSection: $0) == fileCount })
            {
                return (list, section)
            }
            return view.subviews.lazy.compactMap { section(in: $0) }.first
        }
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        guard let (list, section) = windows.lazy.compactMap({ section(in: $0) }).first
        else { throw Failure("Could not find the native file list") }
        let row = IndexPath(item: index, section: section)
        list.scrollToItem(at: row, at: .centeredVertically, animated: false)
        list.layoutIfNeeded()
        try await wait("revealing sidebar row \(index)") { list.cellForItem(at: row) != nil }
        list.selectItem(at: row, animated: false, scrollPosition: [])
        list.delegate?.collectionView?(list, didSelectItemAt: row)
        // A real pointer activation arrives after the requested row has been
        // displayed. Wait for the next display refresh before issuing its action.
        await displayRefresh()
    }

    private func displayRefresh() async {
        await withCheckedContinuation { continuation in
            let receiver = Frame(continuation)
            let link = CADisplayLink(target: receiver, selector: #selector(Frame.fired))
            link.add(to: .main, forMode: .common)
        }
    }

    @MainActor private final class Frame: NSObject {
        let continuation: CheckedContinuation<Void, Never>
        init(_ continuation: CheckedContinuation<Void, Never>) {
            self.continuation = continuation
        }

        @objc func fired(_ link: CADisplayLink) {
            link.invalidate()
            continuation.resume()
        }
    }

    private struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) {
            self.description = description
        }
    }
}

/// A task on the main actor measures how long its continuation couldn't run.
/// Sampling again at each boundary catches a stall that finished before the
/// timer's next callback. The parent process covers a permanently stuck loop.
@MainActor
private final class Heartbeat {
    private var previous = ContinuousClock.now
    private var started = ContinuousClock.now
    private var cpuStart = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
    private var intervalPeak = Duration.zero
    private(set) var longest = Duration.zero

    func monitor() async {
        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .milliseconds(20))
            } catch { return }
            sample()
        }
    }

    private func sample() {
        let now = ContinuousClock.now
        intervalPeak = max(intervalPeak, previous.duration(to: now))
        longest = max(longest, intervalPeak)
        previous = now
    }

    func report(_ phase: String) {
        sample()
        let now = ContinuousClock.now
        let cpu = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
        let cpuTime = Duration.nanoseconds(cpu - cpuStart)
        print(
            "\(phase) · elapsed \(started.duration(to: now)) · process CPU \(cpuTime) · longest main callback gap \(intervalPeak)",
        )
        fflush(nil)
        intervalPeak = .zero
        started = now
        cpuStart = cpu
    }
}
