import Synchronization
import WhereCore

/// Records preference access while retaining the production-shaped plist round trip.
final class RecordingKeyValueStore: KeyValueStore {
    private let backing = InMemoryKeyValueStore()
    private let counts = Mutex((reads: 0, writes: 0))
    var readCount: Int {
        counts.withLock { $0.reads }
    }

    var writeCount: Int {
        counts.withLock { $0.writes }
    }

    func object(forKey defaultName: String) -> Any? {
        counts.withLock { $0.reads += 1 }
        return backing.object(forKey: defaultName)
    }

    func bool(forKey defaultName: String) -> Bool {
        counts.withLock { $0.reads += 1 }
        return backing.bool(forKey: defaultName)
    }

    func set(_ value: Any?, forKey defaultName: String) {
        counts.withLock { $0.writes += 1 }
        backing.set(value, forKey: defaultName)
    }

    func removeObject(forKey defaultName: String) {
        counts.withLock { $0.writes += 1 }
        backing.removeObject(forKey: defaultName)
    }
}
