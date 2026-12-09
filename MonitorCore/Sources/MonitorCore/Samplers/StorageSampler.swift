import Foundation

/// Startup volume, from URL volume resource values (public).
///
/// Reading "available for important usage" costs 5–35 ms (it counts purgeable space) and the
/// value changes slowly, so it is re-read at most every `refreshInterval` and the last value is
/// returned in between. Each real read drops NSURL's cached resource values first: that cache is
/// only flushed by a run loop pass, and the scheduler's queue has none, so a reused URL would
/// otherwise return its first value forever.
public final class StorageSampler: Sampler {
    private let volume: URL
    private let refreshInterval: Duration
    private var last: (value: StorageUsage, time: ContinuousClock.Instant)?

    public init(volume: URL = URL(fileURLWithPath: "/"), refreshInterval: Duration = .seconds(60)) {
        self.volume = volume
        self.refreshInterval = refreshInterval
    }

    public func sample() -> StorageUsage? {
        let now = ContinuousClock.now
        if let last, refreshInterval > .zero, last.time.duration(to: now) < refreshInterval { return last.value }
        var url = volume
        url.removeAllCachedResourceValues()
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? url.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity,
              let available = values.volumeAvailableCapacityForImportantUsage else { return last?.value }
        let usage = StorageUsage(total: UInt64(max(total, 0)), available: UInt64(max(available, 0)))
        last = (usage, now)
        return usage
    }
}
