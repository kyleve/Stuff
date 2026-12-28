/// A single payload category. The on-disk allocation also includes database
/// pages, sidecars and metadata, so it can differ from the sum of these bytes.
public struct ClientStorageUsage: Codable, Equatable, Sendable {
    public let bytes: Int
    public let count: Int

    public init(bytes: Int, count: Int) {
        self.bytes = bytes
        self.count = count
    }
}

/// Keep uploads numeric and closed over known categories. The service attaches
/// the paired device and receipt time. A client cannot name another recipient.
public struct ClientStorageReport: Codable, Equatable, Sendable {
    public let appBuild: Int
    public let storeBytes: Int?
    public let cacheLimitBytes: Int
    public let discussions: ClientStorageUsage
    public let history: ClientStorageUsage
    public let plans: ClientStorageUsage
    public let pulls: ClientStorageUsage
    public let figures: ClientStorageUsage
    public let retained: ClientStorageUsage

    public init(
        appBuild: Int,
        storeBytes: Int?,
        cacheLimitBytes: Int,
        discussions: ClientStorageUsage,
        history: ClientStorageUsage,
        plans: ClientStorageUsage,
        pulls: ClientStorageUsage,
        figures: ClientStorageUsage,
        retained: ClientStorageUsage,
    ) {
        self.appBuild = appBuild
        self.storeBytes = storeBytes
        self.cacheLimitBytes = cacheLimitBytes
        self.discussions = discussions
        self.history = history
        self.plans = plans
        self.pulls = pulls
        self.figures = figures
        self.retained = retained
    }

    /// Keep the download budget, both breakdowns and validation in sync.
    /// Retained records are always separate. Future counters need to remain
    /// optional when decoding reports saved by earlier services.
    public enum Download: CaseIterable, Sendable {
        case pulls
        case plans
        case figures
        case discussions
        case history
    }

    public subscript(download: Download) -> ClientStorageUsage {
        switch download {
            case .pulls: pulls
            case .plans: plans
            case .figures: figures
            case .discussions: discussions
            case .history: history
        }
    }

    public var cacheBytes: Int {
        Download.allCases.reduce(0) { total, category in
            let sum = total.addingReportingOverflow(self[category].bytes)
            return sum.overflow ? Int.max : sum.partialValue
        }
    }

    /// Check untrusted totals before using them in charts or persisting them.
    /// A petabyte per category is well above individual reader capacity and
    /// leaves headroom for sums across categories on supported platforms.
    public var isValid: Bool {
        let byteRange = 0 ... (1 << 50)
        let countRange = 0 ... Int(Int32.max)
        return appBuild >= 0 && byteRange.contains(cacheLimitBytes) && cacheLimitBytes > 0 &&
            (storeBytes.map(byteRange.contains) ?? true) &&
            (Download.allCases.map { self[$0] } + [retained]).allSatisfy {
                byteRange.contains($0.bytes) && countRange.contains($0.count)
            }
    }
}
