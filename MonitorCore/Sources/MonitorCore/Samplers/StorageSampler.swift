import Foundation

/// Startup volume, from URL volume resource values (public).
public final class StorageSampler: Sampler {
    private let volume: URL

    public init(volume: URL = URL(fileURLWithPath: "/")) {
        self.volume = volume
    }

    public func sample() -> StorageUsage? {
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? volume.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity,
              let available = values.volumeAvailableCapacityForImportantUsage else { return nil }
        return StorageUsage(total: UInt64(max(total, 0)), available: UInt64(max(available, 0)))
    }
}
