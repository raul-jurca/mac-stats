import Darwin
import Foundation

/// System memory use, from `host_statistics64(HOST_VM_INFO64)` (Mach, public).
public final class MemorySampler: Sampler {
    private let totalBytes = ProcessInfo.processInfo.physicalMemory
    private let pageSize: UInt64 = {
        var size: vm_size_t = 0
        host_page_size(mach_host_self(), &size)
        return UInt64(size)
    }()

    public init() {}

    public func sample() -> MemoryUsage? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let pages = VMPageCounts(
            pageSize: pageSize,
            internalPages: UInt64(stats.internal_page_count),
            purgeable: UInt64(stats.purgeable_count),
            external: UInt64(stats.external_page_count),
            wired: UInt64(stats.wire_count),
            compressor: UInt64(stats.compressor_page_count),
            free: UInt64(stats.free_count)
        )
        return MemoryUsage(pages: pages, totalBytes: totalBytes)
    }
}
