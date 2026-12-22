import Foundation
import os

/// An append-only, crash-durable journal of opaque `Data` entries.
///
/// `append(_:sync:)` is synchronous and safe from any thread: once it
/// returns, the entry has reached the kernel page cache and survives the
/// *process* dying by any means (crash, kill, jetsam). `.full` sync extends
/// that to kernel panics and power loss via `F_FULLFSYNC`, at
/// millisecond cost — reserve it for entries that warrant it.
///
/// Entries are framed as `[length][crc32][payload]` and written to numbered
/// segment files in the journal's directory. When the journal exceeds its
/// byte budget, the oldest segment is dropped whole (the journal favors the
/// newest entries, like a flight recorder). ``JournalRecovery`` reads a
/// directory back tolerating the torn final entry a crash can leave.
///
/// The journal is payload-agnostic: what the bytes mean, and any ordering
/// or deduplication semantics, belong to the caller.
public final class Journal: Sendable {
    public struct Configuration: Sendable {
        /// Total byte budget across segments; on overflow the oldest
        /// segment is dropped whole.
        public var maximumByteCount: Int

        /// Re-written as the first entry of every segment, so rotation can
        /// never drop it: identity/context entries (say, a session header)
        /// stay recoverable however far the journal rotates. Recovery
        /// returns it like any other entry — expect one copy per surviving
        /// segment.
        public var segmentHeader: Data?

        public init(maximumByteCount: Int, segmentHeader: Data? = nil) {
            self.maximumByteCount = maximumByteCount
            self.segmentHeader = segmentHeader
        }
    }

    /// How durable an individual append must be before it returns.
    public enum Sync: Sendable {
        /// Page cache — survives process death; lost in a kernel panic.
        case processDeath
        /// `F_FULLFSYNC` — survives kernel panics and power loss.
        /// Milliseconds; reserve for the direst entries.
        case full
    }

    private struct SegmentSize: Sendable {
        let index: Int
        let byteCount: Int
    }

    /// Only a fully initialized segment can receive entries. Releasing it closes
    /// its descriptor, even if opening the next segment or writing its header fails.
    private struct Segment: Sendable {
        let index: Int
        let file: FileHandle
        var byteCount = 0
    }

    private enum Writer: Sendable {
        case writable(Segment)
        case needsSegment(index: Int)
        case closed
    }

    private struct State: Sendable {
        var writer: Writer
        var retired: [SegmentSize]
        var droppedSegmentCount = 0
        #if DEBUG
            var pendingShortWrite = false
            var pendingRemovalFailure = false
            var pendingSyncFailure = false
        #endif

        mutating func retire(_ segment: Segment) {
            retired.append(SegmentSize(index: segment.index, byteCount: segment.byteCount))
            writer = .needsSegment(index: segment.index + 1)
        }
    }

    public let directory: URL
    private let maximumByteCount: Int
    private let framedHeader: Data?
    private let state: OSAllocatedUnfairLock<State>

    /// Opens a journal in `directory` (created if needed), continuing after
    /// the highest existing segment so prior entries are never overwritten.
    public init(directory: URL, configuration: Configuration) throws {
        self.directory = directory
        maximumByteCount = configuration.maximumByteCount
        framedHeader = try configuration.segmentHeader.map(JournalFraming.frame)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let existing = try JournalSegments.indexes(in: directory)
        let index = (existing.last ?? 0) + 1
        let retired = try existing.map { index in
            try SegmentSize(
                index: index,
                byteCount: JournalSegments.byteCount(of: index, in: directory),
            )
        }
        state = OSAllocatedUnfairLock(initialState: State(
            writer: .needsSegment(index: index),
            retired: retired,
        ))
        try state.withLock { state in
            _ = try openSegment(index, state: &state)
        }
    }

    /// Append one entry synchronously. A torn write retires its segment
    /// because recovery stops at the first incomplete frame.
    public func append(_ payload: Data, sync: Sync) throws {
        let frame = try JournalFraming.frame(payload)
        try state.withLock { state in
            var segment = try writableSegment(for: frame.count, state: &state)
            try writeFrame(frame, to: &segment, state: &state)
            state.writer = .writable(segment)
            switch sync {
                case .processDeath: break
                case .full:
                    var descriptor = segment.file.fileDescriptor
                    #if DEBUG
                        if state.pendingSyncFailure {
                            state.pendingSyncFailure = false
                            descriptor = -1
                        }
                    #endif
                    guard fcntl(descriptor, F_FULLFSYNC) >= 0 else {
                        throw JournalError.syncFailed(errno: errno)
                    }
            }
            // A failed replacement must leave the last complete checkpoint recoverable.
            trimRetiredSegments(currentBytes: segment.byteCount, state: &state)
        }
    }

    private func writableSegment(for length: Int, state: inout State) throws -> Segment {
        switch state.writer {
            case .closed: throw JournalError.closed
            case let .needsSegment(index):
                return try openSegment(index, state: &state)
            case let .writable(segment):
                if segment.byteCount > 0, segment.byteCount + length > maximumByteCount / 2 {
                    state.retire(segment)
                    return try openSegment(segment.index + 1, state: &state)
                }
                return segment
        }
    }

    private func writeFrame(_ frame: Data, to segment: inout Segment, state: inout State) throws {
        var bytes = frame[...]
        #if DEBUG
            if state.pendingShortWrite {
                state.pendingShortWrite = false
                bytes = frame.prefix(frame.count / 2)
            }
        #endif
        let written = bytes.withUnsafeBytes { buffer in
            write(segment.file.fileDescriptor, buffer.baseAddress, buffer.count)
        }
        guard written >= 0 else { throw JournalError.writeFailed(errno: errno) }
        segment.byteCount += written
        guard written == frame.count else {
            // Only a partial frame poisons the tail. This includes the header
            // written during rotation, before the segment is made writable.
            if written > 0 {
                state.retire(segment)
            }
            throw JournalError.writeFailed(errno: EIO)
        }
    }

    #if DEBUG
        /// Testing seam: the next append writes only half its first frame and
        /// reports failure — the shape of a disk-full torn write.
        @_spi(Testing) public func injectShortWriteOnNextAppend() {
            state.withLock { $0.pendingShortWrite = true }
        }

        /// Exercise the actual kernel error path without closing a live file.
        @_spi(Testing) public func injectFailureOnNextFullSync() {
            state.withLock { $0.pendingSyncFailure = true }
        }

        /// Testing seam: the next segment removal fails —
        /// the accounting must not pretend it succeeded.
        @_spi(Testing) public func injectFailureOnNextRemoval() {
            state.withLock { $0.pendingRemovalFailure = true }
        }
    #endif

    /// Segments dropped so far to stay within the byte budget — each one
    /// took its entries with it.
    public var droppedSegmentCount: Int {
        state.withLock(\.droppedSegmentCount)
    }

    /// Close the journal; further appends throw. Idempotent.
    public func close() {
        state.withLock { $0.writer = .closed }
    }

    private func openSegment(_ index: Int, state: inout State) throws -> Segment {
        // The writer stays in needsSegment until the open and header succeed.
        // Even a smaller subsequent append must retry a failed rotation.
        let descriptor = try JournalSegments.open(index: index, in: directory)
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        var segment = Segment(index: index, file: file)
        if let framedHeader {
            try writeFrame(framedHeader, to: &segment, state: &state)
        }
        state.writer = .writable(segment)
        return segment
    }

    private func trimRetiredSegments(currentBytes: Int, state: inout State) {
        var total = state.retired.reduce(currentBytes) { $0 + $1.byteCount }
        guard total > maximumByteCount else { return }
        // A failed deletion still counts. Keep it for retry and try the next oldest.
        var retained: [SegmentSize] = []
        for segment in state.retired {
            if total > maximumByteCount, removeSegment(segment.index, state: &state) {
                total -= segment.byteCount
                state.droppedSegmentCount += 1
            } else {
                retained.append(segment)
            }
        }
        state.retired = retained
    }

    private func removeSegment(_ index: Int, state: inout State) -> Bool {
        #if DEBUG
            if state.pendingRemovalFailure {
                state.pendingRemovalFailure = false
                return false
            }
        #endif
        do {
            try FileManager.default.removeItem(at: JournalSegments.url(for: index, in: directory))
            return true
        } catch {
            return false
        }
    }
}

public enum JournalError: Error, Equatable {
    case closed
    case entryTooLarge(byteCount: Int)
    case writeFailed(errno: Int32)
    /// The complete entry reached the file, but its durability is uncertain.
    case syncFailed(errno: Int32)
}
