import Foundation
import IOKit

/// Graphics utilization from the IOAccelerator `PerformanceStatistics` property (UNDOCUMENTED).
public final class GPUSampler: Sampler {
    public init() {}

    public func sample() -> GPUUsage? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == kIOReturnSuccess
        else { return nil }
        defer { IOObjectRelease(iterator) }
        var best: GPUUsage?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString,
                                                              kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any],
                  let usage = GPUUsage(performanceStatistics: stats) else { continue }
            if usage.fraction >= (best?.fraction ?? -1) { best = usage }
        }
        return best
    }
}
